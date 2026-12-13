# Runs against a mocked provider: no DigitalOcean credentials or API calls.
mock_provider "digitalocean" {
  mock_data "digitalocean_database_ca" {
    defaults = {
      certificate = "-----BEGIN CERTIFICATE-----\nmock\n-----END CERTIFICATE-----\n"
    }
  }

  mock_resource "digitalocean_database_cluster" {
    defaults = {
      host         = "db.example.com"
      private_host = "private-db.example.com"
      port         = 25060
      database     = "defaultdb"
    }
  }

  mock_resource "digitalocean_database_user" {
    defaults = {
      password = "mock-password"
    }
  }

  mock_resource "digitalocean_database_connection_pool" {
    defaults = {
      host         = "pool.example.com"
      private_host = "private-pool.example.com"
      port         = 25061
    }
  }
}

variables {
  name           = "test"
  engine         = "pg"
  engine_version = "16"
  region         = "tor1"
  databases      = ["app"]
}

run "pool_defaults" {
  command = apply

  variables {
    users = {
      app   = { database = "app", pool = {} }
      admin = {}
    }
  }

  assert {
    condition     = length(digitalocean_database_connection_pool.this) == 1
    error_message = "Creates a pool only for users that ask for one."
  }

  assert {
    condition = (
      digitalocean_database_connection_pool.this["app"].name == "app" &&
      digitalocean_database_connection_pool.this["app"].user == "app" &&
      digitalocean_database_connection_pool.this["app"].db_name == "app" &&
      digitalocean_database_connection_pool.this["app"].mode == "transaction" &&
      digitalocean_database_connection_pool.this["app"].size == 10
    )
    error_message = "Pools the user's database for that user, named after it, in transaction mode with 10 connections."
  }

  assert {
    condition = output.connections["app"] == tomap({
      host              = "db.example.com"
      private_host      = "private-db.example.com"
      port              = "25060"
      user              = "app"
      password          = "mock-password"
      database          = "app"
      ca_certificate    = "-----BEGIN CERTIFICATE-----\nmock\n-----END CERTIFICATE-----\n"
      pool_host         = "pool.example.com"
      pool_private_host = "private-pool.example.com"
      pool_port         = "25061"
      pool_database     = "app"
    })
    error_message = "A pooled user's connections keep the direct details and add the pool's."
  }

  assert {
    condition     = !contains(keys(output.connections["admin"]), "pool_host")
    error_message = "A user without a pool has no pool_* entries."
  }
}

run "pool_options" {
  command = plan

  variables {
    users = {
      app = { pool = { name = "app-session", mode = "session", size = 3 } }
    }
  }

  assert {
    condition = (
      digitalocean_database_connection_pool.this["app"].name == "app-session" &&
      digitalocean_database_connection_pool.this["app"].mode == "session" &&
      digitalocean_database_connection_pool.this["app"].size == 3 &&
      digitalocean_database_connection_pool.this["app"].db_name == "defaultdb"
    )
    error_message = "Uses the given name, mode and size, and the default database for a user without one."
  }
}

run "pool_on_mysql" {
  command = plan

  variables {
    engine         = "mysql"
    engine_version = "8"
    users          = { app = { pool = {} } }
  }

  expect_failures = [digitalocean_database_connection_pool.this]
}

run "bad_pool_mode" {
  command = plan

  variables {
    users = { app = { pool = { mode = "pooled" } } }
  }

  expect_failures = [var.users]
}

run "zero_pool_size" {
  command = plan

  variables {
    users = { app = { pool = { size = 0 } } }
  }

  expect_failures = [var.users]
}

run "duplicate_pool_name" {
  command = plan

  variables {
    users = {
      app   = { pool = {} }
      other = { pool = { name = "app" } }
    }
  }

  expect_failures = [var.users]
}

run "bad_pool_name" {
  command = plan

  variables {
    users = { app = { pool = { name = "app pool" } } }
  }

  expect_failures = [var.users]
}
