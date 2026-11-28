resource "aws_route53_zone" "this" {
  for_each = var.zones

  name    = each.value.domain_name
  comment = "Centralized Private Hosted Zone for ${each.key} interface endpoint"

  vpc {
    vpc_id = var.shared_services_vpc_id
  }

  # Consumer VPC associations are managed centrally via Route 53 Profiles
  lifecycle {
    ignore_changes = [vpc]
  }

  tags = merge(
    {
      Name    = each.value.domain_name
      Service = each.key
    },
    var.tags
  )
}

resource "aws_route53_record" "apex_alias" {
  for_each = var.zones

  zone_id = aws_route53_zone.this[each.key].zone_id
  name    = ""
  type    = "A"

  alias {
    name                   = each.value.endpoint_dns_name
    zone_id                = each.value.endpoint_hosted_zone_id
    evaluate_target_health = true
  }
}

resource "aws_route53_record" "wildcard_alias" {
  for_each = { for k, v in var.zones : k => v if v.create_wildcard_record }

  zone_id = aws_route53_zone.this[each.key].zone_id
  name    = "*"
  type    = "A"

  alias {
    name                   = each.value.endpoint_dns_name
    zone_id                = each.value.endpoint_hosted_zone_id
    evaluate_target_health = true
  }
}
