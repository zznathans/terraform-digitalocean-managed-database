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

    # DigitalOcean fills in engine-specific user settings (e.g. MongoDB roles) that this module
    # doesn't manage, and its API rejects updates that would clear them; MongoDB users then fail
    # with "missing the following required fields: user_settings". Leave settings alone.
    ignore_changes = [settings]
  }
}
