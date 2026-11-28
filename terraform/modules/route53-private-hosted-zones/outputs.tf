output "zone_ids" {
  description = "Map of service key to Route 53 Private Hosted Zone ID"
  value       = { for k, v in aws_route53_zone.this : k => v.zone_id }
}

output "zone_arns" {
  description = "Map of service key to Route 53 Private Hosted Zone ARN"
  value       = { for k, v in aws_route53_zone.this : k => v.arn }
}

output "zone_names" {
  description = "Map of service key to Private Hosted Zone domain name"
  value       = { for k, v in aws_route53_zone.this : k => v.name }
}
