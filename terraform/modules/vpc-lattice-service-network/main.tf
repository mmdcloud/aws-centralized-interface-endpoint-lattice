# ------------------------------------------------------------------------------
# Amazon VPC Lattice Service Network
# ------------------------------------------------------------------------------
resource "aws_vpclattice_service_network" "this" {
  name      = var.name
  auth_type = var.auth_type

  tags = merge(
    {
      Name = var.name
    },
    var.tags
  )
}

resource "aws_vpclattice_auth_policy" "this" {
  count = var.auth_type == "AWS_IAM" && var.auth_policy != null ? 1 : 0

  resource_identifier = aws_vpclattice_service_network.this.arn
  policy              = var.auth_policy
}

# ------------------------------------------------------------------------------
# VPC Lattice Access Logs (CloudWatch Logs)
# ------------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "access_logs" {
  count = var.enable_access_logs ? 1 : 0

  name              = "/aws/vpc-lattice/${var.name}"
  retention_in_days = var.access_logs_retention_days
  kms_key_id        = var.access_logs_kms_key_id

  tags = merge(
    {
      Name           = "${var.name}-access-logs"
      ServiceNetwork = var.name
    },
    var.tags
  )
}

resource "aws_vpclattice_access_log_subscription" "this" {
  count = var.enable_access_logs ? 1 : 0

  resource_identifier      = aws_vpclattice_service_network.this.id
  destination_arn          = aws_cloudwatch_log_group.access_logs[0].arn
  service_network_log_type = var.service_network_log_type

  tags = merge(
    {
      Name = "${var.name}-access-logs"
    },
    var.tags
  )
}

# ------------------------------------------------------------------------------
# Resource Configuration Associations (Service Network -> Resource Gateway)
# ------------------------------------------------------------------------------
resource "aws_vpclattice_service_network_resource_association" "this" {
  for_each = var.resource_configuration_associations

  resource_configuration_identifier = each.value.resource_configuration_id
  service_network_identifier        = aws_vpclattice_service_network.this.id
  private_dns_enabled               = each.value.private_dns_enabled

  tags = merge(
    {
      Name          = "${var.name}-${each.key}-rc-assoc"
      ResourceEntry = each.key
    },
    var.tags
  )
}

# ------------------------------------------------------------------------------
# Service Network VPC Associations (Consumer VPCs 1 & 2 - Lattice-managed PHZ)
# ------------------------------------------------------------------------------
resource "aws_vpclattice_service_network_vpc_association" "this" {
  for_each = var.vpc_associations

  vpc_identifier             = each.value.vpc_id
  service_network_identifier = aws_vpclattice_service_network.this.id
  security_group_ids         = each.value.security_group_ids
  private_dns_enabled        = each.value.private_dns_enabled

  dynamic "dns_options" {
    for_each = each.value.private_dns_enabled ? [1] : []
    content {
      private_dns_preference = each.value.private_dns_preference
      private_dns_specified_domains = contains(
        ["SPECIFIED_DOMAINS_ONLY", "VERIFIED_DOMAINS_AND_SPECIFIED_DOMAINS"],
        each.value.private_dns_preference
      ) ? each.value.private_dns_specified_domains : null
    }
  }

  # Ensure resource configurations (and custom domains) are attached before configuring private DNS
  depends_on = [aws_vpclattice_service_network_resource_association.this]

  tags = merge(
    {
      Name        = "${var.name}-${each.key}-vpc-assoc"
      ConsumerVPC = each.key
    },
    var.tags
  )
}

# ------------------------------------------------------------------------------
# Service Network Endpoints (Consumer VPC 3 - PrivateLink ENIs in VPC CIDR)
# ------------------------------------------------------------------------------
resource "aws_vpc_endpoint" "service_network" {
  for_each = var.service_network_endpoints

  vpc_id              = each.value.vpc_id
  vpc_endpoint_type   = "ServiceNetwork"
  service_network_arn = aws_vpclattice_service_network.this.arn
  subnet_ids          = each.value.subnet_ids
  security_group_ids  = each.value.security_group_ids
  private_dns_enabled = each.value.private_dns_enabled

  dynamic "dns_options" {
    for_each = each.value.private_dns_enabled ? [1] : []
    content {
      dns_record_ip_type     = each.value.dns_record_ip_type
      private_dns_preference = each.value.private_dns_preference
      private_dns_specified_domains = contains(
        ["SPECIFIED_DOMAINS_ONLY", "VERIFIED_DOMAINS_AND_SPECIFIED_DOMAINS"],
        each.value.private_dns_preference
      ) ? each.value.private_dns_specified_domains : null
    }
  }

  depends_on = [aws_vpclattice_service_network_resource_association.this]

  tags = merge(
    {
      Name        = "${var.name}-${each.key}-sn-endpoint"
      ConsumerVPC = each.key
    },
    var.tags
  )
}

# ------------------------------------------------------------------------------
# Multi-Account Sharing of the Service Network via AWS RAM
# ------------------------------------------------------------------------------
resource "aws_ram_resource_share" "service_network" {
  count = length(var.ram_principals) > 0 ? 1 : 0

  name                      = "${var.name}-sn-share"
  allow_external_principals = var.ram_allow_external_principals

  tags = merge(
    {
      Name = "${var.name}-sn-share"
    },
    var.tags
  )
}

resource "aws_ram_resource_association" "service_network" {
  count = length(var.ram_principals) > 0 ? 1 : 0

  resource_arn       = aws_vpclattice_service_network.this.arn
  resource_share_arn = aws_ram_resource_share.service_network[0].arn
}

resource "aws_ram_principal_association" "service_network" {
  for_each = toset(var.ram_principals)

  principal          = each.value
  resource_share_arn = aws_ram_resource_share.service_network[0].arn
}
