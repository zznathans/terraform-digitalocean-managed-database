# PgBouncer pools, one per user that asks for one. Clients connect to the pool's host and port and
# pass the pool's name as the database.
resource "digitalocean_database_connection_pool" "this" {
  for_each = { for name, u in var.users : name => u.pool if u.pool != null }

  cluster_id = digitalocean_database_cluster.this.id
  name       = coalesce(each.value.name, each.key)
  user       = digitalocean_database_user.this[each.key].name
  db_name    = local.user_databases[each.key]
  mode       = each.value.mode
  size       = each.value.size

  # db_name is only a name, so without this the pool could be created before its database.
  depends_on = [digitalocean_database_db.this]

  lifecycle {
    precondition {
      condition     = var.engine == "pg"
      error_message = "User ${each.key}: connection pools only apply to pg clusters, not ${var.engine}."
    }
  }
}

locals {
  pool_connections = {
    for name, pool in digitalocean_database_connection_pool.this : name => {
      pool_host         = pool.host
      pool_private_host = pool.private_host
      pool_port         = tostring(pool.port)
      pool_database     = pool.name
    }
  }
}
