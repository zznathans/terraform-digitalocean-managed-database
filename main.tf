resource "digitalocean_database_cluster" "this" {
  name                 = var.name
  engine               = var.engine
  version              = var.engine_version
  region               = var.region
  size                 = var.size
  node_count           = var.node_count
  private_network_uuid = local.vpc_id
  project_id           = var.project_id
  tags                 = var.tags
}

# CA that signs the cluster's TLS certificates, for clients that verify the server (sslmode
# verify-ca / verify-full). DigitalOcean issues none for MongoDB clusters: the API answers
# "404 CA not found for cluster", so it isn't read for them.
locals {
  has_ca = var.engine != "mongodb"
}

data "digitalocean_database_ca" "this" {
  count      = local.has_ca ? 1 : 0
  cluster_id = digitalocean_database_cluster.this.id
}
