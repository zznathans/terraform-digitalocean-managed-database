output "id" {
  value       = digitalocean_database_cluster.this.id
  description = "ID of the database cluster."
}

output "urn" {
  value       = digitalocean_database_cluster.this.urn
  description = "URN of the database cluster."
}

output "vpc_id" {
  value       = local.vpc_id
  description = "ID of the VPC the cluster is in, whether created or looked up. Null when the region's default VPC is used."
}

output "vpc_peering_ids" {
  value       = { for peer, peering in digitalocean_vpc_peering.this : peer => peering.id }
  description = "IDs of the VPC peerings, keyed by the peer VPC's name."
}

output "host" {
  value       = digitalocean_database_cluster.this.host
  description = "Public hostname of the cluster."
}

output "private_host" {
  value       = digitalocean_database_cluster.this.private_host
  description = "Hostname of the cluster inside its VPC."
}

output "port" {
  value       = digitalocean_database_cluster.this.port
  description = "Port the cluster listens on."
}

output "database" {
  value       = digitalocean_database_cluster.this.database
  description = "Name of the cluster's default database."
}

output "user" {
  value       = digitalocean_database_cluster.this.user
  description = "Name of the cluster's default admin user."
}

output "password" {
  value       = digitalocean_database_cluster.this.password
  sensitive   = true
  description = "Password of the cluster's default admin user."
}

output "uri" {
  value       = digitalocean_database_cluster.this.uri
  sensitive   = true
  description = "Connection URI for the public hostname, with the admin credentials."
}

output "private_uri" {
  value       = digitalocean_database_cluster.this.private_uri
  sensitive   = true
  description = "Connection URI for the VPC hostname, with the admin credentials."
}

output "ca_certificate" {
  value       = one(data.digitalocean_database_ca.this[*].certificate)
  description = "PEM CA certificate that signs the cluster's TLS certificates, for clients that verify the server. Null for MongoDB, which DigitalOcean issues no CA for."
}

output "databases" {
  value       = sort(keys(digitalocean_database_db.this))
  description = "Names of the databases the module created."
}

output "users" {
  value = {
    for name, user in digitalocean_database_user.this : name => {
      password = user.password
      role     = user.role
    }
  }
  sensitive   = true
  description = "The created users, keyed by name: their password and role (primary or normal)."
}

output "connections" {
  value       = local.connections
  sensitive   = true
  description = "Connection details for each created user, keyed by user name, all strings: host, private_host, port, user, password, database and ca_certificate (except for MongoDB), plus pool_host, pool_private_host, pool_port and pool_database for a user with a pool."
}

output "metrics" {
  value       = local.metrics
  sensitive   = true
  description = "With metrics_credentials = true: the account's metrics username and password and the cluster's metrics endpoint, all strings. Null otherwise."
}
