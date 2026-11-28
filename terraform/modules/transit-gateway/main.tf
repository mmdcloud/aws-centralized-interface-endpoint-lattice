# ----------------------------------------------------------------------
# AWS Transit Gateway (Central Routing Hub)
# ----------------------------------------------------------------------
resource "aws_ec2_transit_gateway" "this" {
  description                     = var.description
  amazon_side_asn                 = var.amazon_side_asn
  auto_accept_shared_attachments  = var.auto_accept_shared_attachments
  default_route_table_association = "disable"
  default_route_table_propagation = "disable"
  dns_support                     = "enable"
  vpn_ecmp_support                = "enable"

  tags = merge(
    {
      Name = var.name
    },
    var.tags
  )
}

# ----------------------------------------------------------------------
# VPC Attachments
# ----------------------------------------------------------------------
resource "aws_ec2_transit_gateway_vpc_attachment" "shared_services" {
  transit_gateway_id = aws_ec2_transit_gateway.this.id
  vpc_id             = var.shared_services_attachment.vpc_id
  subnet_ids         = var.shared_services_attachment.subnet_ids
  dns_support        = "enable"

  tags = merge(
    {
      Name = coalesce(var.shared_services_attachment.name, "${var.name}-shared-services-att")
      Role = "shared-services"
    },
    var.tags
  )
}

resource "aws_ec2_transit_gateway_vpc_attachment" "consumers" {
  for_each = var.consumer_attachments

  transit_gateway_id = aws_ec2_transit_gateway.this.id
  vpc_id             = each.value.vpc_id
  subnet_ids         = each.value.subnet_ids
  dns_support        = "enable"

  tags = merge(
    {
      Name = coalesce(each.value.name, "${var.name}-${each.key}-att")
      Role = "consumer"
    },
    var.tags
  )
}

# ----------------------------------------------------------------------
# Transit Gateway Route Tables (Hub-and-Spoke Segmentation)
# ----------------------------------------------------------------------
# Consumer Route Table: allows consumer VPCs to route ONLY to Shared Services VPC
# (and optionally to other consumers if enable_consumer_to_consumer_routing is true)
resource "aws_ec2_transit_gateway_route_table" "consumer" {
  transit_gateway_id = aws_ec2_transit_gateway.this.id

  tags = merge(
    {
      Name = "${var.name}-consumer-rt"
    },
    var.tags
  )
}

# Shared Services Route Table: allows return traffic from Shared Services endpoints
# back to all Consumer VPCs
resource "aws_ec2_transit_gateway_route_table" "shared_services" {
  transit_gateway_id = aws_ec2_transit_gateway.this.id

  tags = merge(
    {
      Name = "${var.name}-shared-services-rt"
    },
    var.tags
  )
}

# ----------------------------------------------------------------------
# Route Table Associations
# ----------------------------------------------------------------------
resource "aws_ec2_transit_gateway_route_table_association" "shared_services" {
  transit_gateway_attachment_id  = aws_ec2_transit_gateway_vpc_attachment.shared_services.id
  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.shared_services.id
}

resource "aws_ec2_transit_gateway_route_table_association" "consumers" {
  for_each = aws_ec2_transit_gateway_vpc_attachment.consumers

  transit_gateway_attachment_id  = each.value.id
  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.consumer.id
}

# ----------------------------------------------------------------------
# Route Table Propagations
# ----------------------------------------------------------------------
# Shared Services CIDR propagates into the Consumer Route Table
resource "aws_ec2_transit_gateway_route_table_propagation" "shared_services_to_consumer" {
  transit_gateway_attachment_id  = aws_ec2_transit_gateway_vpc_attachment.shared_services.id
  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.consumer.id
}

# All Consumer CIDRs propagate into the Shared Services Route Table
resource "aws_ec2_transit_gateway_route_table_propagation" "consumer_to_shared_services" {
  for_each = aws_ec2_transit_gateway_vpc_attachment.consumers

  transit_gateway_attachment_id  = each.value.id
  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.shared_services.id
}

# Optional: East-West routing between Consumer VPCs (disabled by default for isolation)
resource "aws_ec2_transit_gateway_route_table_propagation" "consumer_to_consumer" {
  for_each = var.enable_consumer_to_consumer_routing ? aws_ec2_transit_gateway_vpc_attachment.consumers : {}

  transit_gateway_attachment_id  = each.value.id
  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.consumer.id
}

# ----------------------------------------------------------------------
# Multi-Account Sharing via AWS Resource Access Manager (RAM)
# ----------------------------------------------------------------------
resource "aws_ram_resource_share" "tgw" {
  count = length(var.ram_principals) > 0 ? 1 : 0

  name                      = "${var.name}-tgw-share"
  allow_external_principals = var.ram_allow_external_principals

  tags = merge(
    {
      Name = "${var.name}-tgw-share"
    },
    var.tags
  )
}

resource "aws_ram_resource_association" "tgw" {
  count = length(var.ram_principals) > 0 ? 1 : 0

  resource_arn       = aws_ec2_transit_gateway.this.arn
  resource_share_arn = aws_ram_resource_share.tgw[0].arn
}

resource "aws_ram_principal_association" "tgw" {
  for_each = toset(var.ram_principals)

  principal          = each.value
  resource_share_arn = aws_ram_resource_share.tgw[0].arn
}
