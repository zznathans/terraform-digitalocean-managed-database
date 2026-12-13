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
