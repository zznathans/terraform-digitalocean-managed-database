locals {
  vpc_peers = toset(try(var.vpc.peers, []))
}

data "digitalocean_vpc" "peer" {
  for_each = local.vpc_peers

  name = each.value
}

resource "digitalocean_vpc_peering" "this" {
  for_each = local.vpc_peers

  name    = "${var.vpc.name}-${each.value}"
  vpc_ids = [local.vpc_id, data.digitalocean_vpc.peer[each.value].id]
}
