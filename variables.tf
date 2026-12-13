variable "name" {
  type        = string
  description = "Name of the database cluster."
}

variable "engine" {
  type        = string
  description = "Database engine: pg, mysql, valkey, redis, mongodb, kafka or opensearch."

  validation {
    condition     = contains(["pg", "mysql", "valkey", "redis", "mongodb", "kafka", "opensearch"], var.engine)
    error_message = "engine must be one of: pg, mysql, valkey, redis, mongodb, kafka, opensearch."
  }
}

variable "engine_version" {
  type        = string
  description = "Major version of the engine, e.g. \"16\" for PostgreSQL 16."
}

variable "region" {
  type        = string
  description = "DigitalOcean region slug, e.g. \"tor1\"."
}

variable "size" {
  type        = string
  default     = "db-s-1vcpu-1gb"
  description = "Node size slug."
}

variable "node_count" {
  type        = number
  default     = 1
  description = "Number of nodes in the cluster: 1 for a single node, more for standby nodes."

  validation {
    condition     = var.node_count >= 1
    error_message = "node_count must be at least 1."
  }
}

variable "vpc" {
  type = object({
    name        = string
    create      = optional(bool, false)
    ip_range    = optional(string)
    description = optional(string)
    peers       = optional(list(string), [])
  })
  default     = null
  description = <<-EOT
    VPC to place the cluster in. Null uses the region's default VPC.
    name:        the VPC's name. With create = false (the default) it must already exist in region.
    create:      true creates a new VPC with this name in region.
    ip_range:    CIDR for a new VPC, e.g. "10.20.0.0/24". Null lets DigitalOcean pick one.
    description: description for a new VPC.
    peers:       names of existing VPCs to peer this VPC with, one peering each. They may be in
                 other regions, but their IP ranges must not overlap this VPC's.
  EOT

  validation {
    condition     = var.vpc == null || try(length(trimspace(var.vpc.name)) > 0, false)
    error_message = "vpc.name must not be empty."
  }

  validation {
    condition     = var.vpc == null || try(var.vpc.create, false) || (try(var.vpc.ip_range, null) == null && try(var.vpc.description, null) == null)
    error_message = "vpc.ip_range and vpc.description only apply when vpc.create = true."
  }

  validation {
    condition     = try(var.vpc.ip_range, null) == null || can(cidrhost(var.vpc.ip_range, 0))
    error_message = "vpc.ip_range must be a CIDR block, e.g. \"10.20.0.0/24\"."
  }

  validation {
    condition     = var.vpc == null || try(alltrue([for p in var.vpc.peers : length(trimspace(p)) > 0]), false)
    error_message = "vpc.peers must not contain empty names."
  }

  validation {
    condition     = var.vpc == null || try(length(distinct(var.vpc.peers)) == length(var.vpc.peers), false)
    error_message = "vpc.peers must not list the same VPC twice."
  }

  validation {
    condition     = var.vpc == null || try(!contains(var.vpc.peers, var.vpc.name), false)
    error_message = "vpc.peers must not include the cluster's own VPC."
  }
}

variable "project_id" {
  type        = string
  default     = null
  description = "ID of the DigitalOcean project to assign the cluster to. Null uses the account's default project."
}

variable "tags" {
  type        = list(string)
  default     = []
  description = "Tags to apply to the cluster."
}

variable "databases" {
  type        = list(string)
  default     = []
  description = "Databases to create in the cluster. Only pg, mysql and mongodb clusters have databases."

  validation {
    condition     = length(distinct(var.databases)) == length(var.databases)
    error_message = "databases must not list the same name twice."
  }

  validation {
    condition     = alltrue([for d in var.databases : length(trimspace(d)) > 0])
    error_message = "databases must not contain empty names."
  }

  validation {
    condition     = !contains(var.databases, "defaultdb")
    error_message = "defaultdb is created with the cluster; leave it out of databases."
  }
}

variable "users" {
  type = map(object({
    mysql_auth_plugin = optional(string)
    database          = optional(string)
  }))
  default     = {}
  description = <<-EOT
    Users to create in the cluster, keyed by user name. Redis and Valkey clusters have no extra users.
    mysql_auth_plugin: MySQL only. caching_sha2_password (DigitalOcean's default) or
                       mysql_native_password, for clients that don't support the newer plugin.
    database:          the database this user's entry in the connections output points at; one of
                       databases, or null for the cluster's default database. pg, mysql and
                       mongodb only.
  EOT

  validation {
    condition     = alltrue([for u in keys(var.users) : length(trimspace(u)) > 0])
    error_message = "users must not contain empty names."
  }

  validation {
    condition     = !contains(keys(var.users), "doadmin")
    error_message = "doadmin is the cluster's built-in admin user; leave it out of users."
  }

  validation {
    condition = alltrue([
      for u in values(var.users) :
      u.mysql_auth_plugin == null || contains(["caching_sha2_password", "mysql_native_password"], coalesce(u.mysql_auth_plugin, "-"))
    ])
    error_message = "users[*].mysql_auth_plugin must be caching_sha2_password or mysql_native_password."
  }
}

variable "metrics_credentials" {
  type        = bool
  default     = false
  description = "Read the account's database metrics credentials and expose them, with the cluster's metrics endpoint, in the metrics output. They are shared by every cluster in the DigitalOcean account."
}
