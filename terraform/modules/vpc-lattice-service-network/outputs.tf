output "service_network_id" {
  description = "ID of the VPC Lattice Service Network"
  value       = aws_vpclattice_service_network.this.id
}

output "service_network_arn" {
  description = "ARN of the VPC Lattice Service Network"
  value       = aws_vpclattice_service_network.this.arn
}

output "resource_association_ids" {
  description = "Map of Resource Configuration key to Service Network Resource Association ID"
  value       = { for k, v in aws_vpclattice_service_network_resource_association.this : k => v.id }
}

output "vpc_association_ids" {
  description = "Map of Consumer VPC key to Service Network VPC Association ID"
  value       = { for k, v in aws_vpclattice_service_network_vpc_association.this : k => v.id }
}

output "service_network_endpoints" {
  description = "Map of Consumer VPC key to Service Network Endpoint details"
  value = {
    for k, v in aws_vpc_endpoint.service_network : k => {
      id                    = v.id
      arn                   = v.arn
      network_interface_ids = v.network_interface_ids
      dns_entry             = v.dns_entry
    }
  }
}

output "access_log_group_arn" {
  description = "ARN of the CloudWatch Log Group receiving VPC Lattice access logs (if enabled)"
  value       = try(aws_cloudwatch_log_group.access_logs[0].arn, null)
}

output "access_log_subscription_arn" {
  description = "ARN of the VPC Lattice access log subscription (if enabled)"
  value       = try(aws_vpclattice_access_log_subscription.this[0].arn, null)
}

output "ram_resource_share_arn" {
  description = "ARN of the AWS RAM resource share for the Service Network (if created)"
  value       = try(aws_ram_resource_share.service_network[0].arn, null)
}
