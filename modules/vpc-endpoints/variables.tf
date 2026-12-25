variable "vpc_id" {
  description = "ID of the existing VPC in which the S3 gateway and interface endpoints are created."
  type        = string

  validation {
    condition     = can(regex("^vpc-[0-9a-f]{8}([0-9a-f]{9})?$", var.vpc_id))
    error_message = "vpc_id must be a valid AWS VPC ID (for example, vpc-0123456789abcdef0)."
  }
}

variable "vpc_cidr" {
  description = "IPv4 CIDR block of the VPC. The shared interface endpoint security group allows HTTPS (443/TCP) ingress from this range only."
  type        = string

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "vpc_cidr must be a valid IPv4 CIDR block (for example, 10.0.0.0/16)."
  }
}

variable "route_table_ids" {
  description = "Route table IDs that receive an S3 gateway endpoint. Exactly one gateway endpoint is created per entry, associated with only that route table."
  type        = set(string)
  default     = []

  validation {
    condition     = alltrue([for id in var.route_table_ids : can(regex("^rtb-[0-9a-f]{8}([0-9a-f]{9})?$", id))])
    error_message = "Every entry in route_table_ids must be a valid AWS route table ID (for example, rtb-0123456789abcdef0)."
  }
}

variable "interface_endpoints" {
  description = "Interface endpoints to create, keyed by a logical name. Each entry takes the AWS service short name (for example, ssm, secretsmanager, or ecr.api), the subnets that receive an endpoint network interface, and whether to enable private DNS (disabled when omitted)."
  type = map(object({
    service     = string
    subnet_ids  = list(string)
    private_dns = optional(bool, false)
  }))
  default = {}

  validation {
    condition = alltrue([
      for endpoint in var.interface_endpoints :
      can(regex("^[a-z0-9]+([.-][a-z0-9]+)*$", endpoint.service)) && !strcontains(endpoint.service, "amazonaws")
    ])
    error_message = "Every interface_endpoints entry must set service to an AWS service short name such as ssm, secretsmanager, or ecr.api, not a full regional service name."
  }

  validation {
    condition = alltrue([
      for endpoint in var.interface_endpoints :
      length(endpoint.subnet_ids) >= 1 && alltrue([for id in endpoint.subnet_ids : can(regex("^subnet-[0-9a-f]{8}([0-9a-f]{9})?$", id))])
    ])
    error_message = "Every interface_endpoints entry must list at least one valid AWS subnet ID in subnet_ids (for example, subnet-0123456789abcdef0)."
  }
}

variable "tags" {
  description = "Common tags applied to all taggable resources created by this module."
  type        = map(string)
  default     = {}

  validation {
    condition     = alltrue([for k, v in var.tags : length(k) >= 1 && length(k) <= 128 && length(v) <= 256])
    error_message = "Tag keys must be 1-128 characters and tag values must be at most 256 characters."
  }
}
