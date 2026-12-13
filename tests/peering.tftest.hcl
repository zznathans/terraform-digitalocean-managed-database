# Runs against a mocked provider: no DigitalOcean credentials or API calls.
mock_provider "digitalocean" {
  mock_resource "digitalocean_vpc" {
    defaults = {
      id = "created-vpc-id"
    }
  }
}

# Each peer gets its own ID, so the tests can tell which VPC a peering points at.
override_data {
  target = data.digitalocean_vpc.peer["shared-tor1"]
  values = { id = "shared-tor1-id" }
}

override_data {
  target = data.digitalocean_vpc.peer["ops-nyc3"]
  values = { id = "ops-nyc3-id" }
}

variables {
  name           = "test"
  engine         = "pg"
  engine_version = "16"
  region         = "tor1"
}

run "no_peers" {
  command = plan

  variables {
    vpc = { name = "myapp-tor1", create = true }
  }

  assert {
    condition     = length(digitalocean_vpc_peering.this) == 0 && length(data.digitalocean_vpc.peer) == 0
    error_message = "Creates no peerings when peers is empty."
  }
}

run "peers" {
  command = apply

  variables {
    vpc = {
      name   = "myapp-tor1"
      create = true
      peers  = ["shared-tor1", "ops-nyc3"]
    }
  }

  assert {
    condition     = length(digitalocean_vpc_peering.this) == 2
    error_message = "Creates one peering per peer."
  }

  assert {
    condition     = digitalocean_vpc_peering.this["ops-nyc3"].vpc_ids == toset(["created-vpc-id", "ops-nyc3-id"])
    error_message = "Peers the cluster's VPC with the named VPC."
  }

  assert {
    condition     = digitalocean_vpc_peering.this["shared-tor1"].name == "myapp-tor1-shared-tor1"
    error_message = "Names each peering after both VPCs."
  }

  assert {
    condition     = keys(output.vpc_peering_ids) == ["ops-nyc3", "shared-tor1"]
    error_message = "vpc_peering_ids is keyed by peer name."
  }
}

run "duplicate_peer" {
  command = plan

  variables {
    vpc = { name = "myapp-tor1", create = true, peers = ["shared-tor1", "shared-tor1"] }
  }

  expect_failures = [var.vpc]
}

run "self_peer" {
  command = plan

  variables {
    vpc = { name = "myapp-tor1", create = true, peers = ["myapp-tor1"] }
  }

  expect_failures = [var.vpc]
}

run "empty_peer_name" {
  command = plan

  variables {
    vpc = { name = "myapp-tor1", create = true, peers = [""] }
  }

  expect_failures = [var.vpc]
}
