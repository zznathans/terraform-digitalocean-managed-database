# Account-wide credentials for the clusters' Prometheus endpoints; only read when asked for.
data "digitalocean_database_metrics_credentials" "this" {
  count = var.metrics_credentials ? 1 : 0
}

locals {
  metrics = var.metrics_credentials ? {
    username = data.digitalocean_database_metrics_credentials.this[0].username
    password = data.digitalocean_database_metrics_credentials.this[0].password
    endpoint = try(digitalocean_database_cluster.this.metrics_endpoints[0], "")
  } : null
}
