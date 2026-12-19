# Runs against a mocked provider: no DigitalOcean credentials or API calls.
mock_provider "digitalocean" {
  mock_data "digitalocean_database_ca" {
    defaults = {
      certificate = "-----BEGIN CERTIFICATE-----\nmock\n-----END CERTIFICATE-----\n"
    }
  }

  mock_resource "digitalocean_database_cluster" {
    defaults = {
      host              = "db.example.com"
      private_host      = "private-db.example.com"
      port              = 25060
      database          = "defaultdb"
      metrics_endpoints = ["https://db.example.com:9273/metrics"]
    }
  }

  mock_resource "digitalocean_database_user" {
    defaults = {
      password = "mock-password"
    }
  }

  mock_data "digitalocean_database_metrics_credentials" {
    defaults = {
      username = "metrics-user"
      password = "metrics-password"
    }
  }
}

variables {
  name           = "test"
  engine         = "pg"
  engine_version = "16"
  region         = "tor1"
}

run "connections" {
  command = apply

  variables {
    databases = ["app"]
    users = {
      app   = { database = "app" }
      admin = {}
    }
  }

  assert {
    condition = output.connections["app"] == tomap({
      host           = "db.example.com"
      private_host   = "private-db.example.com"
      port           = "25060"
      user           = "app"
      password       = "mock-password"
      database       = "app"
      ca_certificate = "-----BEGIN CERTIFICATE-----\nmock\n-----END CERTIFICATE-----\n"
    })
    error_message = "connections carries the cluster's hosts and port, and the user's credentials and database, as strings."
  }

  assert {
    condition     = output.connections["admin"].database == "defaultdb"
    error_message = "A user without a database points at the cluster's default database."
  }

  assert {
    condition     = output.metrics == null
    error_message = "metrics is null unless metrics_credentials is set."
  }

  assert {
    condition     = length(data.digitalocean_database_metrics_credentials.this) == 0
    error_message = "Doesn't read metrics credentials unless asked."
  }
}

run "ca_certificate" {
  command = apply

  assert {
    condition     = output.ca_certificate == "-----BEGIN CERTIFICATE-----\nmock\n-----END CERTIFICATE-----\n"
    error_message = "ca_certificate is the cluster's CA."
  }

  assert {
    condition     = data.digitalocean_database_ca.this[0].cluster_id == digitalocean_database_cluster.this.id
    error_message = "Reads the CA of the module's cluster."
  }
}

run "default_database_by_name" {
  command = apply

  variables {
    users = { app = { database = "defaultdb" } }
  }

  assert {
    condition     = output.connections["app"].database == "defaultdb"
    error_message = "Accepts the cluster's default database by name."
  }
}

run "unknown_database" {
  command = plan

  variables {
    databases = ["app"]
    users     = { app = { database = "other" } }
  }

  expect_failures = [digitalocean_database_user.this]
}

run "database_on_kafka" {
  command = plan

  variables {
    engine         = "kafka"
    engine_version = "3.8"
    users          = { app = { database = "app" } }
  }

  expect_failures = [digitalocean_database_user.this]
}

run "metrics" {
  command = apply

  variables {
    metrics_credentials = true
  }

  assert {
    condition = output.metrics == {
      username = "metrics-user"
      password = "metrics-password"
      endpoint = "https://db.example.com:9273/metrics"
    }
    error_message = "metrics carries the account's credentials and the cluster's endpoint."
  }
}

run "mongodb_has_no_ca" {
  command = apply

  variables {
    engine         = "mongodb"
    engine_version = "8"
    databases      = ["app"]
    users          = { app = { database = "app" } }
  }

  assert {
    condition     = length(data.digitalocean_database_ca.this) == 0
    error_message = "Doesn't read the CA of a MongoDB cluster, which has none."
  }

  assert {
    condition     = !contains(keys(output.connections["app"]), "ca_certificate")
    error_message = "A MongoDB user's connections entry has no ca_certificate."
  }

  assert {
    condition     = output.ca_certificate == null
    error_message = "ca_certificate is null for MongoDB."
  }
}
