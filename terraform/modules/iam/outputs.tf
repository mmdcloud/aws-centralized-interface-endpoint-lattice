output "arn" {
  description = "ARN of the IAM role"
  value       = aws_iam_role.role.arn
}

output "name" {
  description = "Name of the IAM role"
  value       = aws_iam_role.role.name
}

output "policy_arn" {
  description = "ARN of the custom IAM policy (if created)"
  value       = try(aws_iam_policy.policy[0].arn, null)
}

output "instance_profile_name" {
  description = "Name of the IAM instance profile (if created)"
  value       = try(aws_iam_instance_profile.this[0].name, null)
}

output "instance_profile_arn" {
  description = "ARN of the IAM instance profile (if created)"
  value       = try(aws_iam_instance_profile.this[0].arn, null)
}
