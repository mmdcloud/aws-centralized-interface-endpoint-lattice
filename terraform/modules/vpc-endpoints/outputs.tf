output "endpoints" {
  description = "Map of created VPC endpoints with IDs, ARNs, and DNS entries"
  value = {
    for k, v in aws_vpc_endpoint.interface : k => {
      id                      = v.id
      arn                     = v.arn
      service_name            = v.service_name
      regional_dns_name       = v.dns_entry[0].dns_name
      regional_hosted_zone_id = v.dns_entry[0].hosted_zone_id
      network_interface_ids   = v.network_interface_ids
    }
  }
}

output "endpoint_ids" {
  description = "Map of endpoint key to VPC endpoint ID"
  value       = { for k, v in aws_vpc_endpoint.interface : k => v.id }
}
