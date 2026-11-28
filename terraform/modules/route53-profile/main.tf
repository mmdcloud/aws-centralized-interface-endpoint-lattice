resource "aws_route53profiles_profile" "this" {
  name = var.name

  tags = merge(
    {
      Name = var.name
    },
    var.tags
  )
}

# Attach centralized Private Hosted Zones to the Route 53 Profile
resource "aws_route53profiles_resource_association" "phz" {
  for_each = var.hosted_zone_arns

  name         = "${var.name}-${each.key}-phz"
  profile_id   = aws_route53profiles_profile.this.id
  resource_arn = each.value
}

# Associate the Route 53 Profile with every Consumer VPC (same-account consumer VPCs)
resource "aws_route53profiles_association" "consumer_vpcs" {
  for_each = var.consumer_vpc_ids

  name        = "${var.name}-${each.key}"
  profile_id  = aws_route53profiles_profile.this.id
  resource_id = each.value

  depends_on = [aws_route53profiles_resource_association.phz]

  tags = merge(
    {
      Name        = "${var.name}-${each.key}"
      ConsumerVPC = each.key
    },
    var.tags
  )
}

# Multi-account sharing of the Route 53 Profile via AWS RAM
resource "aws_ram_resource_share" "profile" {
  count = length(var.ram_principals) > 0 ? 1 : 0

  name                      = "${var.name}-r53-profile-share"
  allow_external_principals = var.ram_allow_external_principals

  tags = merge(
    {
      Name = "${var.name}-r53-profile-share"
    },
    var.tags
  )
}

resource "aws_ram_resource_association" "profile" {
  count = length(var.ram_principals) > 0 ? 1 : 0

  resource_arn       = aws_route53profiles_profile.this.arn
  resource_share_arn = aws_ram_resource_share.profile[0].arn
}

resource "aws_ram_principal_association" "profile" {
  for_each = toset(var.ram_principals)

  principal          = each.value
  resource_share_arn = aws_ram_resource_share.profile[0].arn
}
