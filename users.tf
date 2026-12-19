resource "digitalocean_database_user" "this" {
  for_each = var.users

  cluster_id        = digitalocean_database_cluster.this.id
  name              = each.key
  mysql_auth_plugin = each.value.mysql_auth_plugin

  lifecycle {
    precondition {
      condition     = !contains(["redis", "valkey"], var.engine)
      error_message = "${var.engine} clusters only have their built-in user; leave users empty."
    }

    precondition {
      condition     = each.value.mysql_auth_plugin == null || var.engine == "mysql"
      error_message = "User ${each.key}: mysql_auth_plugin only applies to mysql clusters."
    }

    precondition {
      condition     = each.value.database == null || contains(["pg", "mysql", "mongodb"], var.engine)
      error_message = "User ${each.key}: database only applies to pg, mysql and mongodb clusters."
    }

    precondition {
      condition     = each.value.database == null || contains(var.databases, coalesce(each.value.database, "-")) || each.value.database == digitalocean_database_cluster.this.database
      error_message = "User ${each.key}: database \"${coalesce(each.value.database, "-")}\" must be listed in databases, or be the cluster's default database."
    }

    # DigitalOcean fills in engine-specific user settings (e.g. MongoDB roles) that this module
    # doesn't manage, and its API rejects updates that would clear them; MongoDB users then fail
    # with "missing the following required fields: user_settings". Leave settings alone.
    ignore_changes = [settings]
  }
}

locals {
  user_databases = {
    for name, u in var.users : name => try(coalesce(u.database, digitalocean_database_cluster.this.database), "")
  }

  # Every value is a string, so an entry can be passed as-is to a module that takes map(string),
  # such as a secret store.
  # A user with a pool also gets pool_* entries; the direct ones stay, so each client can choose.
  # ca_certificate is left out for MongoDB, which has no CA (main.tf).
  connections = {
    for name, user in digitalocean_database_user.this : name => tomap(merge(
      {
        host         = digitalocean_database_cluster.this.host
        private_host = digitalocean_database_cluster.this.private_host
        port         = tostring(digitalocean_database_cluster.this.port)
        user         = user.name
        password     = user.password
        database     = local.user_databases[name]
      },
      local.has_ca ? { ca_certificate = data.digitalocean_database_ca.this[0].certificate } : {},
      try(local.pool_connections[name], {}),
    ))
  }
}
