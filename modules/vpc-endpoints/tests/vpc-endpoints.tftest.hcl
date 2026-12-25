mock_provider "aws" {
  # The module builds endpoint service names from the current region.
  mock_data "aws_region" {
    defaults = {
      name = "us-east-1"
    }
  }
}

run "plan_gateway_and_interface_endpoints" {
  command = plan

  variables {
    vpc_id          = "vpc-0123456789abcdef0"
    vpc_cidr        = "10.0.0.0/16"
    route_table_ids = ["rtb-0123456789abcdef0", "rtb-0123456789abcdef1"]

    interface_endpoints = {
      ssm = {
        service     = "ssm"
        subnet_ids  = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
        private_dns = true
      }
      secretsmanager = {
        service     = "secretsmanager"
        subnet_ids  = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
        private_dns = false
      }
    }

    tags = {
      Environment = "test"
    }
  }

  override_resource {
    target = aws_vpc_endpoint.interface["ssm"]
    values = {
      id        = "vpce-0123456789aaaaaa0"
      dns_entry = [{ dns_name = "vpce-ssm.us-east-1.vpce.amazonaws.com", hosted_zone_id = "Z01234567AAAAAAAAA" }]
    }
  }

  override_resource {
    target = aws_vpc_endpoint.interface["secretsmanager"]
    values = {
      id        = "vpce-0123456789bbbbbb1"
      dns_entry = [{ dns_name = "vpce-secretsmanager.us-east-1.vpce.amazonaws.com", hosted_zone_id = "Z01234567BBBBBBBBB" }]
    }
  }

  assert {
    condition     = length(aws_vpc_endpoint.interface) == 2
    error_message = "Expected exactly two interface endpoints, one per interface_endpoints entry."
  }

  assert {
    condition     = length(aws_security_group.endpoints[0].ingress) == 1
    error_message = "Expected exactly one ingress rule on the interface endpoint security group."
  }

  assert {
    condition = [
      for rule in aws_security_group.endpoints[0].ingress :
      rule.from_port == 443
      && rule.to_port == 443
      && rule.protocol == "tcp"
      && tolist(rule.cidr_blocks) == tolist([var.vpc_cidr])
    ] == [true]
    error_message = "Expected the ingress rule to allow only HTTPS (443/TCP) from vpc_cidr."
  }

  assert {
    condition     = length(aws_security_group.endpoints[0].egress) == 0
    error_message = "Expected no egress rules on the interface endpoint security group."
  }

  assert {
    condition = alltrue([
      for name, endpoint in aws_vpc_endpoint.interface :
      endpoint.vpc_endpoint_type == "Interface"
      && endpoint.service_name == "com.amazonaws.us-east-1.${var.interface_endpoints[name].service}"
      && endpoint.subnet_ids == toset(var.interface_endpoints[name].subnet_ids)
      && endpoint.private_dns_enabled == var.interface_endpoints[name].private_dns
      && one(endpoint.security_group_ids) == aws_security_group.endpoints[0].id
    ])
    error_message = "Expected every interface endpoint to use the regional service name, its subnets and private_dns flag, and the shared security group."
  }

  assert {
    condition = alltrue([
      for route_table_id, endpoint in aws_vpc_endpoint.s3_gateway :
      endpoint.vpc_endpoint_type == "Gateway"
      && endpoint.service_name == "com.amazonaws.us-east-1.s3"
      && one(endpoint.route_table_ids) == route_table_id
    ])
    error_message = "Expected one S3 gateway endpoint per route table, each associated with only its own route table."
  }

  assert {
    condition = (
      length(output.gateway_endpoint_ids) == 2
      && alltrue([for route_table_id, endpoint_id in output.gateway_endpoint_ids : endpoint_id == aws_vpc_endpoint.s3_gateway[route_table_id].id])
      && output.interface_endpoint_ids == {
        ssm            = "vpce-0123456789aaaaaa0"
        secretsmanager = "vpce-0123456789bbbbbb1"
      }
      && output.interface_endpoint_dns_names == {
        ssm            = ["vpce-ssm.us-east-1.vpce.amazonaws.com"]
        secretsmanager = ["vpce-secretsmanager.us-east-1.vpce.amazonaws.com"]
      }
    )
    error_message = "Expected endpoint ID and DNS name outputs keyed by route table ID and interface endpoint name."
  }
}

run "plan_gateway_only" {
  command = plan

  variables {
    vpc_id          = "vpc-0123456789abcdef0"
    vpc_cidr        = "10.0.0.0/16"
    route_table_ids = ["rtb-0123456789abcdef0"]
  }

  assert {
    condition     = length(aws_vpc_endpoint.interface) == 0 && length(aws_security_group.endpoints) == 0
    error_message = "Expected no interface endpoints and no security group when interface_endpoints is empty."
  }

  assert {
    condition     = length(aws_vpc_endpoint.s3_gateway) == 1 && length(output.interface_endpoint_dns_names) == 0
    error_message = "Expected only the S3 gateway endpoint and empty interface outputs when interface_endpoints is empty."
  }
}

run "plan_interface_endpoint_defaults" {
  command = plan

  variables {
    vpc_id   = "vpc-0123456789abcdef0"
    vpc_cidr = "10.0.0.0/16"

    interface_endpoints = {
      kms = {
        service    = "kms"
        subnet_ids = ["subnet-0123456789abcdef0"]
      }
    }
  }

  assert {
    condition     = aws_vpc_endpoint.interface["kms"].private_dns_enabled == false
    error_message = "Expected private DNS to be disabled when private_dns is omitted."
  }

  assert {
    condition     = length(aws_vpc_endpoint.s3_gateway) == 0
    error_message = "Expected no S3 gateway endpoints when route_table_ids is omitted."
  }
}

run "rejects_full_service_name" {
  command = plan

  variables {
    vpc_id   = "vpc-0123456789abcdef0"
    vpc_cidr = "10.0.0.0/16"

    interface_endpoints = {
      ssm = {
        service     = "com.amazonaws.us-east-1.ssm"
        subnet_ids  = ["subnet-0123456789abcdef0"]
        private_dns = true
      }
    }
  }

  expect_failures = [var.interface_endpoints]
}
