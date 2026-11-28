output "resource_gateway_id" {
  description = "ID of the VPC Lattice Resource Gateway"
  value       = aws_vpclattice_resource_gateway.this.id
}

output "resource_gateway_arn" {
  description = "ARN of the VPC Lattice Resource Gateway"
  value       = aws_vpclattice_resource_gateway.this.arn
}

output "resource_gateway_status" {
  description = "Status of the VPC Lattice Resource Gateway"
  value       = aws_vpclattice_resource_gateway.this.status
}

output "resource_configurations" {
  description = "Map of created VPC Lattice Resource Configurations"
  value = {
    for k, v in aws_vpclattice_resource_configuration.this : k => {
      id                 = v.id
      arn                = v.arn
      name               = v.name
      custom_domain_name = v.custom_domain_name
    }
  }
}

output "custom_domain_names" {
  description = "List of custom domain names configured across Resource Configurations"
  value = compact([
    for k, v in aws_vpclattice_resource_configuration.this : v.custom_domain_name
  ])
}

output "domain_verification_records" {
  description = "TXT DNS verification records for Resource Configurations with verify_domain = true"
  value = {
    for k, v in aws_vpclattice_domain_verification.this : k => {
      id               = v.id
      txt_record_name  = v.txt_record_name
      txt_record_value = v.txt_record_value
      status           = v.status
    }
  }
}

output "ram_resource_share_arn" {
  description = "ARN of the AWS RAM resource share for Resource Configurations (if created)"
  value       = try(aws_ram_resource_share.resource_configs[0].arn, null)
}
