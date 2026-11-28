data "aws_region" "current" {}

resource "aws_vpc_endpoint" "interface" {
  for_each = var.endpoints

  vpc_id              = var.vpc_id
  service_name        = coalesce(each.value.service_name, "com.amazonaws.${data.aws_region.current.region}.${each.value.service_name_suffix}")
  vpc_endpoint_type   = "Interface"
  subnet_ids          = var.subnet_ids
  security_group_ids  = var.security_group_ids
  private_dns_enabled = each.value.private_dns_enabled
  ip_address_type     = each.value.ip_address_type
  policy              = each.value.policy

  dns_options {
    dns_record_ip_type = each.value.ip_address_type
  }

  tags = merge(
    {
      Name        = "${var.name_prefix}-${each.key}-vpce"
      Service     = each.key
      Centralized = "true"
    },
    var.tags
  )
}
