# terraform-digitalocean-managed-database

Terraform / OpenTofu module for a DigitalOcean managed database cluster.

## Usage

```hcl
module "db" {
  source = "git::https://github.com/zznathans/terraform-digitalocean-managed-database.git?ref=<version>"

  name           = "myapp"
  engine         = "pg"
  engine_version = "16"
  region         = "tor1"
}
```

## VPC

Leave `vpc` unset to use the region's default VPC. To use an existing VPC, give its name; it
must be in the same region as the cluster:

```hcl
  vpc = { name = "prod-tor1" }
```

To have the module create the VPC, set `create = true`. `ip_range` and `description` are
optional and only apply to a new VPC; without `ip_range`, DigitalOcean picks a free range.

```hcl
  vpc = {
    name     = "myapp-tor1"
    create   = true
    ip_range = "10.20.0.0/24"
  }
```

A created VPC is destroyed with the module, so don't put other resources in it that should
outlive the cluster; create the VPC outside the module and pass its name instead.

### Peering

`peers` lists other existing VPCs, by name, to peer the cluster's VPC with. The module creates
one `digitalocean_vpc_peering` per peer, named `<vpc>-<peer>`. Peers can be in other regions,
but their IP ranges must not overlap the cluster's VPC, and a pair of VPCs can only be peered
once, so leave out any VPC that is already peered with this one elsewhere. Peering needs a named
VPC; the region's default VPC can't be used.

```hcl
  vpc = {
    name   = "myapp-tor1"
    create = true
    peers  = ["shared-tor1", "ops-nyc3"]
  }
```

Peer VPCs are looked up when planning, so they must exist before this module is planned; a
VPC created in the same configuration can't be a peer on the first apply.

## Databases and users

```hcl
  databases = ["app", "analytics"]
  users = {
    app      = {}
    readonly = {}
  }
```

DigitalOcean generates each user's password; read it from the `users` output, e.g.
`module.db.users["app"].password`. New users get no privileges on the databases beyond
DigitalOcean's defaults, so grant those with a tool such as the `postgresql` or `mysql`
provider.

- Databases apply to `pg`, `mysql` and `mongodb` clusters. `defaultdb` exists already and can't
  be listed.
- Users apply to every engine but `redis` and `valkey`, which only have their built-in user.
  `doadmin` is the built-in admin user and can't be listed.
- On MySQL, `mysql_auth_plugin = "mysql_native_password"` supports clients that can't use the
  default `caching_sha2_password`:

  ```hcl
    users = { legacy = { mysql_auth_plugin = "mysql_native_password" } }
  ```

`users[*].database` names the database a user's `connections` entry points at. It must be one of
`databases` or the cluster's default database (`defaultdb`), and defaults to the latter.

```hcl
  databases = ["app"]
  users     = { app = { database = "app" } }
```

### Connection pools (PostgreSQL)

Give a user a `pool` to put a PgBouncer connection pool in front of its database:

```hcl
  databases = ["app"]
  users = {
    app = {
      database = "app"
      pool     = {}                       # transaction mode, 10 connections, named "app"
    }
    worker = {
      database = "app"
      pool     = { name = "app-session", mode = "session", size = 3 }
    }
  }
```

- `mode`: `transaction` (default), `session` or `statement`. Transaction mode shares server
  connections best, but breaks session state: `LISTEN`, session-level advisory locks, `SET`
  without `LOCAL`, and server-side prepared statements on some drivers. Use `session` for
  clients that need those, or connect them directly.
- `size`: server connections the pool opens (default 10). The total across all pools can't exceed
  the connections the cluster's size allows; DigitalOcean rejects the pool otherwise.
- `name`: defaults to the user's name. Clients pass it as the database name when connecting to
  the pool.

The user's `connections` entry gains `pool_host`, `pool_private_host`, `pool_port` and
`pool_database`, next to the direct `host`, `port` and `database`, so each client can choose.

Users' engine-specific settings (Kafka ACLs, OpenSearch ACLs, MongoDB roles) aren't managed by
this module yet; changes DigitalOcean makes to them are ignored.

## Connection details and metrics

`connections` holds everything a client needs, keyed by user name. Every value is a string, so
an entry can go straight into a module that takes `map(string)`, such as
[`terraform-google-secret-manager-secret`](https://github.com/zznathans/terraform-google-secret-manager-secret):

```json
{
  "host": "...", "private_host": "...", "port": "25060",
  "user": "app", "password": "...", "database": "app",
  "ca_certificate": "-----BEGIN CERTIFICATE-----\n...",
  "pool_host": "...", "pool_private_host": "...", "pool_port": "25061", "pool_database": "app"
}
```

The `pool_*` entries are only there for a user with a `pool`.

`ca_certificate` is the CA that signs the cluster's certificates, so clients can verify the
server, e.g. PostgreSQL `sslmode=verify-full` with it as `sslrootcert`. It's also available as
the `ca_certificate` output. DigitalOcean issues no CA for MongoDB clusters, so for them
`connections` has no `ca_certificate` and the output is null.

With `metrics_credentials = true`, `metrics` holds the credentials for the cluster's Prometheus
endpoint: `username`, `password` and `endpoint`. The credentials are shared by every database
cluster in the DigitalOcean account.

Both outputs are sensitive, and Terraform won't `for_each` over a sensitive value. To create one
thing per user, iterate over the map you pass as `users` and index the output with its keys:

```hcl
locals {
  users = { app = { database = "app" } }
}

module "db" {
  source = "..."
  # ...
  users = local.users
}

module "secret" {
  for_each = local.users
  source   = "git::https://github.com/zznathans/terraform-google-secret-manager-secret.git?ref=<version>"

  project   = "my-gcp-project"
  secret_id = "myapp-db-${each.key}"
  data      = module.db.connections[each.key]
}
```

## Requirements

| Name | Version |
|------|---------|
| Terraform / OpenTofu | `>= 1.3.0` |
| [digitalocean](https://registry.terraform.io/providers/digitalocean/digitalocean/latest) | `~> 2.0` |

## Inputs

| Name | Type | Default | Description |
|------|------|---------|-------------|
| `name` | `string` | | Name of the database cluster. |
| `engine` | `string` | | `pg`, `mysql`, `valkey`, `redis`, `mongodb`, `kafka` or `opensearch`. |
| `engine_version` | `string` | | Major version of the engine, e.g. `"16"`. |
| `region` | `string` | | DigitalOcean region slug, e.g. `"tor1"`. |
| `size` | `string` | `"db-s-1vcpu-1gb"` | Node size slug. |
| `node_count` | `number` | `1` | Number of nodes; more than 1 adds standby nodes. |
| `vpc` | `object` | `null` | VPC to place the cluster in; see [VPC](#vpc). Null uses the region's default VPC. |
| `project_id` | `string` | `null` | Project to assign the cluster to. Null uses the default project. |
| `tags` | `list(string)` | `[]` | Tags to apply to the cluster. |
| `databases` | `list(string)` | `[]` | Databases to create; see [Databases and users](#databases-and-users). |
| `users` | `map(object)` | `{}` | Users to create, keyed by name; see [Databases and users](#databases-and-users). |
| `metrics_credentials` | `bool` | `false` | Expose the metrics credentials and endpoint in `metrics`; see [Connection details and metrics](#connection-details-and-metrics). |

## Outputs

| Name | Description |
|------|-------------|
| `id` | ID of the database cluster. |
| `urn` | URN of the database cluster. |
| `vpc_id` | ID of the cluster's VPC, created or looked up. Null when the default VPC is used. |
| `vpc_peering_ids` | IDs of the VPC peerings, keyed by peer VPC name. |
| `host` | Public hostname. |
| `private_host` | Hostname inside the VPC. |
| `port` | Port the cluster listens on. |
| `database` | Default database name. |
| `user` | Default admin user. |
| `password` | Default admin user's password (sensitive). |
| `uri` | Public connection URI with admin credentials (sensitive). |
| `private_uri` | VPC connection URI with admin credentials (sensitive). |
| `ca_certificate` | CA certificate that signs the cluster's TLS certificates. Null for `mongodb`. |
| `databases` | Names of the databases the module created. |
| `users` | Created users, keyed by name: `password` and `role` (sensitive). |
| `connections` | Per-user connection details, all strings, with `pool_*` entries for pooled users (sensitive); see [Connection details and metrics](#connection-details-and-metrics). |
| `metrics` | Metrics `username`, `password` and `endpoint`, or null (sensitive). |

## Releases

Releases are cut by semantic-release on every push to `main`, from
[Conventional Commits](https://www.conventionalcommits.org/) messages (`feat:`, `fix:`,
`feat!:` for breaking changes). Tags are plain versions, e.g. `1.2.0`.

## License

MIT. See [LICENSE](LICENSE).
