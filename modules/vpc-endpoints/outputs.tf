output "gateway_endpoint_ids" {
  description = "Map of route table ID to the S3 gateway VPC endpoint ID created for it."
  value       = { for route_table_id, endpoint in aws_vpc_endpoint.s3_gateway : route_table_id => endpoint.id }
}

output "interface_endpoint_ids" {
  description = "Map of interface endpoint name (key of interface_endpoints) to VPC endpoint ID."
  value       = { for name, endpoint in aws_vpc_endpoint.interface : name => endpoint.id }
}

output "interface_endpoint_dns_names" {
  description = "Map of interface endpoint name (key of interface_endpoints) to the list of DNS names of its endpoint network interfaces."
  value       = { for name, endpoint in aws_vpc_endpoint.interface : name => [for entry in endpoint.dns_entry : entry.dns_name] }
}
