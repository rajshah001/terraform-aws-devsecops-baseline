# vpc-endpoints

S3 gateway and interface VPC endpoints for an existing VPC.

- One `aws_vpc_endpoint` of type `Gateway` for S3 per entry of `route_table_ids`, each associated only with its own route table.
- One `aws_vpc_endpoint` of type `Interface` per entry of `interface_endpoints`, with service names built as `com.amazonaws.<region>.<service>`.
- A single `aws_security_group` shared by every interface endpoint, allowing HTTPS (443/TCP) ingress from `vpc_cidr` only. It is not created when `interface_endpoints` is empty and defines no egress rules, because security groups are stateful.

## Usage

```hcl
module "vpc_endpoints" {
  source = "git::https://github.com/rajshah001/terraform-aws-devsecops-baseline.git//modules/vpc-endpoints?ref=v1.0.0"

  vpc_id   = "vpc-0123456789abcdef0"
  vpc_cidr = "10.0.0.0/16"

  route_table_ids = [
    "rtb-0123456789abcdef0",
    "rtb-0123456789abcdef1",
  ]

  interface_endpoints = {
    ssm = {
      service     = "ssm"
      subnet_ids  = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
      private_dns = true
    }
    secretsmanager = {
      service     = "secretsmanager"
      subnet_ids  = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
      private_dns = true
    }
  }

  tags = {
    Environment = "production"
    ManagedBy   = "opentofu"
  }
}
```

## Requirements

| Name | Version |
| --- | --- |
| OpenTofu or Terraform | >= 1.6.0 |
| `hashicorp/aws` provider | ~> 5.0 |

## Inputs

| Name | Description | Type | Default | Required |
| --- | --- | --- | --- | --- |
| `interface_endpoints` | Interface endpoints to create, keyed by a logical name. Each entry takes the AWS service short name (`service`, for example `ssm`, `secretsmanager`, or `ecr.api`), the subnets that receive an endpoint network interface (`subnet_ids`), and whether to enable private DNS (`private_dns`, disabled when omitted). | `map(object({ service = string, subnet_ids = list(string), private_dns = optional(bool, false) }))` | `{}` | no |
| `route_table_ids` | Route table IDs that receive an S3 gateway endpoint. Exactly one gateway endpoint is created per entry, associated with only that route table. | `set(string)` | `[]` | no |
| `tags` | Common tags applied to all taggable resources created by this module. | `map(string)` | `{}` | no |
| `vpc_cidr` | IPv4 CIDR block of the VPC. The shared interface endpoint security group allows HTTPS (443/TCP) ingress from this range only. | `string` | n/a | yes |
| `vpc_id` | ID of the existing VPC in which the S3 gateway and interface endpoints are created. | `string` | n/a | yes |

## Outputs

| Name | Description |
| --- | --- |
| `gateway_endpoint_ids` | Map of route table ID to the S3 gateway VPC endpoint ID created for it. |
| `interface_endpoint_dns_names` | Map of interface endpoint name (key of `interface_endpoints`) to the list of DNS names of its endpoint network interfaces. |
| `interface_endpoint_ids` | Map of interface endpoint name (key of `interface_endpoints`) to VPC endpoint ID. |

## Private DNS

`private_dns = true` requires an AWS service that supports private DNS and a VPC with DNS resolution and DNS hostnames enabled.

## Tests

`tests/vpc-endpoints.tftest.hcl` plans the module against a mocked `aws` provider. Run it from this directory:

```bash
tofu init -backend=false
tofu test
```
