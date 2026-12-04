# Role
resource "aws_iam_role" "role" {
  name               = var.role_name
  description        = var.role_description
  assume_role_policy = var.assume_role_policy
  tags               = var.tags
}

# Custom Policy (optional)
resource "aws_iam_policy" "policy" {
  count = var.policy != null ? 1 : 0

  name        = coalesce(var.policy_name, "${var.role_name}-policy")
  description = var.policy_description
  policy      = var.policy
  tags        = var.tags
}

# Custom Role-Policy Attachment
resource "aws_iam_role_policy_attachment" "role-policy-attachment" {
  count = var.policy != null ? 1 : 0

  role       = aws_iam_role.role.name
  policy_arn = aws_iam_policy.policy[0].arn
}

# Additional Managed / Existing Policy Attachments
resource "aws_iam_role_policy_attachment" "additional" {
  for_each = toset(var.additional_policy_arns)

  role       = aws_iam_role.role.name
  policy_arn = each.value
}

# Optional EC2 Instance Profile
resource "aws_iam_instance_profile" "this" {
  count = var.create_instance_profile ? 1 : 0

  name = coalesce(var.instance_profile_name, var.role_name)
  role = aws_iam_role.role.name
  tags = var.tags
}
