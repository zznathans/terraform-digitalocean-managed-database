# Runs against a mocked provider: no DigitalOcean credentials or API calls.
mock_provider "digitalocean" {
  mock_resource "digitalocean_database_user" {
    defaults = {
      password = "mock-password"
      role     = "normal"
    }
  }
}

variables {
  name           = "test"
  engine         = "pg"
  engine_version = "16"
  region         = "tor1"
}

run "none" {
  command = plan

  assert {
    condition     = length(digitalocean_database_db.this) == 0 && length(digitalocean_database_user.this) == 0
    error_message = "Creates no databases or users by default."
  }
}

run "databases_and_users" {
  command = apply

  variables {
    databases = ["app", "analytics"]
    users = {
      app      = {}
      readonly = {}
    }
  }

  assert {
    condition     = output.databases == tolist(["analytics", "app"])
    error_message = "Creates each database."
  }

  assert {
    condition     = digitalocean_database_db.this["app"].cluster_id == digitalocean_database_cluster.this.id
    error_message = "Creates databases in the module's cluster."
  }

  assert {
    condition     = toset(keys(digitalocean_database_user.this)) == toset(["app", "readonly"])
    error_message = "Creates each user, named by its key."
  }

  assert {
    condition     = output.users["app"].password == "mock-password"
    error_message = "users output carries each user's password."
  }
}

run "mysql_auth_plugin" {
  command = plan

  variables {
    engine         = "mysql"
    engine_version = "8"
    users          = { legacy = { mysql_auth_plugin = "mysql_native_password" } }
  }

  assert {
    condition     = digitalocean_database_user.this["legacy"].mysql_auth_plugin == "mysql_native_password"
    error_message = "Passes mysql_auth_plugin through."
  }
}

run "mysql_auth_plugin_on_pg" {
  command = plan

  variables {
    users = { legacy = { mysql_auth_plugin = "mysql_native_password" } }
  }

  expect_failures = [digitalocean_database_user.this]
}

run "bad_mysql_auth_plugin" {
  command = plan

  variables {
    engine         = "mysql"
    engine_version = "8"
    users          = { legacy = { mysql_auth_plugin = "sha256_password" } }
  }

  expect_failures = [var.users]
}

run "databases_on_valkey" {
  command = plan

  variables {
    engine         = "valkey"
    engine_version = "8"
    databases      = ["app"]
  }

  expect_failures = [digitalocean_database_db.this]
}

run "users_on_valkey" {
  command = plan

  variables {
    engine         = "valkey"
    engine_version = "8"
    users          = { app = {} }
  }

  expect_failures = [digitalocean_database_user.this]
}

run "duplicate_database" {
  command = plan

  variables {
    databases = ["app", "app"]
  }

  expect_failures = [var.databases]
}

run "default_database" {
  command = plan

  variables {
    databases = ["defaultdb"]
  }

  expect_failures = [var.databases]
}

run "admin_user" {
  command = plan

  variables {
    users = { doadmin = {} }
  }

  expect_failures = [var.users]
}
