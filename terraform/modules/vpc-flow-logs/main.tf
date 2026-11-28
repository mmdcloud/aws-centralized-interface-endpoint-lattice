data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

resource "aws_cloudwatch_log_group" "flow_logs" {
  for_each = var.vpc_ids

  name              = "/aws/vpc-flow-logs/${var.name_prefix}-${each.key}"
  retention_in_days = var.retention_in_days
  kms_key_id        = var.kms_key_id

  tags = merge(
    {
      Name = "${var.name_prefix}-${each.key}-flow-logs"
      VPC  = each.key
    },
    var.tags
  )
}

resource "aws_iam_role" "flow_logs" {
  name = "${var.name_prefix}-vpc-flow-logs-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowVPCFlowLogsAssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
        Action = "sts:AssumeRole"
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
          ArnLike = {
            "aws:SourceArn" = "arn:aws:ec2:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:*"
          }
        }
      }
    ]
  })

  tags = var.tags
}

resource "aws_iam_role_policy" "flow_logs" {
  name = "${var.name_prefix}-vpc-flow-logs-policy"
  role = aws_iam_role.flow_logs.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowWriteFlowLogsToCloudWatch"
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Resource = [
          for lg in aws_cloudwatch_log_group.flow_logs : "${lg.arn}:*"
        ]
      }
    ]
  })
}

resource "aws_flow_log" "this" {
  for_each = var.vpc_ids

  iam_role_arn             = aws_iam_role.flow_logs.arn
  log_destination          = aws_cloudwatch_log_group.flow_logs[each.key].arn
  traffic_type             = var.traffic_type
  vpc_id                   = each.value
  max_aggregation_interval = var.max_aggregation_interval

  tags = merge(
    {
      Name = "${var.name_prefix}-${each.key}-flow-log"
      VPC  = each.key
    },
    var.tags
  )
}
