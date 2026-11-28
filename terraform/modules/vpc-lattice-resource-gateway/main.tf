# ------------------------------------------------------------------------------
# Amazon VPC Lattice Resource Gateway (Shared Services VPC)
# ------------------------------------------------------------------------------
resource "aws_vpclattice_resource_gateway" "this" {
  name                   = var.name
  vpc_id                 = var.vpc_id
  subnet_ids             = var.subnet_ids
  security_group_ids     = var.security_group_ids
  ip_address_type        = var.ip_address_type
  ipv4_addresses_per_eni = var.ip_address_type != "IPV6" ? var.ipv4_addresses_per_eni : null

  tags = merge(
    {
      Name = var.name
    },
    var.tags
  )
}

# ------------------------------------------------------------------------------
# Optional Domain Verification (for non-AWS custom domains owned by the user)
# ------------------------------------------------------------------------------
resource "aws_vpclattice_domain_verification" "this" {
  for_each = {
    for k, v in var.resource_configurations : k => v
    if v.verify_domain && v.custom_domain_name != null
  }

  domain_name = each.value.custom_domain_name

  tags = merge(
    {
      Name          = "${var.name}-${each.key}-domain-verification"
      ResourceEntry = each.key
    },
    var.tags
  )
}

# ------------------------------------------------------------------------------
# VPC Lattice Resource Configurations (DNS-based / IP-based)
# ------------------------------------------------------------------------------
resource "aws_vpclattice_resource_configuration" "this" {
  for_each = var.resource_configurations

  name                                           = each.value.name
  resource_gateway_identifier                    = aws_vpclattice_resource_gateway.this.id
  type                                           = each.value.type
  protocol                                       = each.value.protocol
  port_ranges                                    = each.value.port_ranges
  custom_domain_name                             = each.value.custom_domain_name
  domain_verification_id                         = each.value.verify_domain && each.value.custom_domain_name != null ? aws_vpclattice_domain_verification.this[each.key].id : each.value.domain_verification_id
  allow_association_to_shareable_service_network = each.value.allow_association_to_shareable_service_network

  resource_configuration_definition {
    dynamic "dns_resource" {
      for_each = each.value.dns_resource != null ? [each.value.dns_resource] : []
      content {
        domain_name     = dns_resource.value.domain_name
        ip_address_type = dns_resource.value.ip_address_type
      }
    }

    dynamic "ip_resource" {
      for_each = each.value.ip_resource != null ? [each.value.ip_resource] : []
      content {
        ip_address = ip_resource.value.ip_address
      }
    }
  }

  tags = merge(
    {
      Name          = each.value.name
      ResourceEntry = each.key
    },
    var.tags
  )
}

# ------------------------------------------------------------------------------
# Multi-Account Sharing of Resource Configurations via AWS RAM
# ------------------------------------------------------------------------------
locals {
  enable_ram_share = length(var.ram_principals) > 0 && var.share_resource_configurations
}

resource "aws_ram_resource_share" "resource_configs" {
  count = local.enable_ram_share ? 1 : 0

  name                      = "${var.name}-rc-share"
  allow_external_principals = var.ram_allow_external_principals

  tags = merge(
    {
      Name = "${var.name}-rc-share"
    },
    var.tags
  )
}

resource "aws_ram_resource_association" "resource_configs" {
  for_each = local.enable_ram_share ? aws_vpclattice_resource_configuration.this : {}

  resource_arn       = each.value.arn
  resource_share_arn = aws_ram_resource_share.resource_configs[0].arn
}

resource "aws_ram_principal_association" "resource_configs" {
  for_each = local.enable_ram_share ? toset(var.ram_principals) : toset([])

  principal          = each.value
  resource_share_arn = aws_ram_resource_share.resource_configs[0].arn
}
