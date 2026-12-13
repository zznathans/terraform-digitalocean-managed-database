resource "digitalocean_database_db" "this" {
  for_each = toset(var.databases)

  cluster_id = digitalocean_database_cluster.this.id
  name       = each.value

  lifecycle {
    precondition {
      condition     = contains(["pg", "mysql", "mongodb"], var.engine)
      error_message = "databases only apply to pg, mysql and mongodb clusters, not ${var.engine}."
    }
  }
}
