output "profile_id" {
  description = "ID of the Route 53 Profile"
  value       = aws_route53profiles_profile.this.id
}

output "profile_arn" {
  description = "ARN of the Route 53 Profile"
  value       = aws_route53profiles_profile.this.arn
}

output "resource_association_ids" {
  description = "Map of service key to Route 53 Profile resource association ID"
  value       = { for k, v in aws_route53profiles_resource_association.phz : k => v.id }
}

output "vpc_association_ids" {
  description = "Map of consumer VPC key to Route 53 Profile VPC association ID"
  value       = { for k, v in aws_route53profiles_association.consumer_vpcs : k => v.id }
}

output "ram_resource_share_arn" {
  description = "ARN of the AWS RAM resource share for the Route 53 Profile (if enabled)"
  value       = try(aws_ram_resource_share.profile[0].arn, null)
}
