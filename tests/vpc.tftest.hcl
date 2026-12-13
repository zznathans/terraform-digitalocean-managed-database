# Runs against a mocked provider: no DigitalOcean credentials or API calls.
mock_provider "digitalocean" {
  mock_data "digitalocean_vpc" {
    defaults = {
      id     = "existing-vpc-id"
      region = "tor1"
    }
  }

  mock_resource "digitalocean_vpc" {
    defaults = {
      id = "created-vpc-id"
    }
  }
}

variables {
  name           = "test"
  engine         = "pg"
  engine_version = "16"
  region         = "tor1"
}

run "default_vpc" {
  command = plan

  assert {
    condition     = length(digitalocean_vpc.this) == 0 && length(data.digitalocean_vpc.this) == 0
    error_message = "Neither creates nor looks up a VPC when vpc is unset."
  }

  # private_network_uuid is computed, so the mock fills it in; check what the module passes.
  assert {
    condition     = output.vpc_id == null
    error_message = "Passes no VPC ID when vpc is unset."
  }
}

run "existing_vpc" {
  command = apply

  variables {
    vpc = { name = "prod-tor1" }
  }

  assert {
    condition     = length(digitalocean_vpc.this) == 0 && length(data.digitalocean_vpc.this) == 1
    error_message = "Looks up the VPC instead of creating one."
  }

  assert {
    condition     = digitalocean_database_cluster.this.private_network_uuid == "existing-vpc-id"
    error_message = "Puts the cluster in the looked-up VPC."
  }

  assert {
    condition     = output.vpc_id == "existing-vpc-id"
    error_message = "vpc_id is the looked-up VPC."
  }
}

run "existing_vpc_wrong_region" {
  command = plan

  variables {
    region = "nyc3"
    vpc    = { name = "prod-tor1" }
  }

  expect_failures = [data.digitalocean_vpc.this]
}

run "create_vpc" {
  command = apply

  variables {
    vpc = {
      name     = "myapp-tor1"
      create   = true
      ip_range = "10.20.0.0/24"
    }
  }

  assert {
    condition     = length(digitalocean_vpc.this) == 1 && length(data.digitalocean_vpc.this) == 0
    error_message = "Creates the VPC instead of looking one up."
  }

  assert {
    condition     = digitalocean_vpc.this[0].region == "tor1" && digitalocean_vpc.this[0].ip_range == "10.20.0.0/24"
    error_message = "Creates the VPC in the cluster's region with the given range."
  }

  assert {
    condition     = digitalocean_database_cluster.this.private_network_uuid == "created-vpc-id"
    error_message = "Puts the cluster in the created VPC."
  }
}

run "ip_range_without_create" {
  command = plan

  variables {
    vpc = { name = "prod-tor1", ip_range = "10.20.0.0/24" }
  }

  expect_failures = [var.vpc]
}

run "bad_ip_range" {
  command = plan

  variables {
    vpc = { name = "myapp-tor1", create = true, ip_range = "10.20.0.0" }
  }

  expect_failures = [var.vpc]
}

run "empty_name" {
  command = plan

  variables {
    vpc = { name = " " }
  }

  expect_failures = [var.vpc]
}
