data "aws_region" "current" {}

locals {
  create_security_group = length(var.interface_endpoints) > 0
}

# ------------------------------------------------------------------------------
# S3 Gateway Endpoints (one per route table)
# ------------------------------------------------------------------------------

resource "aws_vpc_endpoint" "s3_gateway" {
  for_each = var.route_table_ids

  vpc_id            = var.vpc_id
  service_name      = "com.amazonaws.${data.aws_region.current.name}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [each.value]

  tags = merge(var.tags, {
    Name = "s3-gateway-${each.value}"
  })
}

# ------------------------------------------------------------------------------
# Shared Security Group for Interface Endpoints
# ------------------------------------------------------------------------------

resource "aws_security_group" "endpoints" {
  count = local.create_security_group ? 1 : 0

  name_prefix = "vpc-endpoints-"
  description = "Allow HTTPS (443/TCP) to interface VPC endpoints from the VPC CIDR"
  vpc_id      = var.vpc_id

  ingress {
    description = "HTTPS from the VPC CIDR"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  tags = merge(var.tags, {
    Name = "vpc-endpoints"
  })
}

# ------------------------------------------------------------------------------
# Interface Endpoints
# ------------------------------------------------------------------------------

resource "aws_vpc_endpoint" "interface" {
  for_each = var.interface_endpoints

  vpc_id              = var.vpc_id
  service_name        = "com.amazonaws.${data.aws_region.current.name}.${each.value.service}"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = each.value.subnet_ids
  private_dns_enabled = each.value.private_dns
  security_group_ids  = [aws_security_group.endpoints[0].id]

  tags = merge(var.tags, {
    Name = each.key
  })
}
