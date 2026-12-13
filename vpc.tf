locals {
  create_vpc = try(var.vpc.create, false)
  lookup_vpc = var.vpc != null && !local.create_vpc

  vpc_id = (
    local.create_vpc ? digitalocean_vpc.this[0].id :
    local.lookup_vpc ? data.digitalocean_vpc.this[0].id :
    null
  )
}

resource "digitalocean_vpc" "this" {
  count = local.create_vpc ? 1 : 0

  name        = var.vpc.name
  region      = var.region
  ip_range    = var.vpc.ip_range
  description = var.vpc.description
}

data "digitalocean_vpc" "this" {
  count = local.lookup_vpc ? 1 : 0

  name = var.vpc.name

  lifecycle {
    postcondition {
      condition     = self.region == var.region
      error_message = "VPC \"${var.vpc.name}\" is in region ${self.region}, but the cluster is in ${var.region}. A cluster can only join a VPC in its own region."
    }
  }
}
