output "flow_log_ids" {
  description = "Map of VPC key to Flow Log ID"
  value       = { for k, v in aws_flow_log.this : k => v.id }
}

output "log_group_arns" {
  description = "Map of VPC key to CloudWatch Log Group ARN"
  value       = { for k, v in aws_cloudwatch_log_group.flow_logs : k => v.arn }
}
