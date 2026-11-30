data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

data "aws_ec2_managed_prefix_list" "vpc_lattice" {
  name = "com.amazonaws.${data.aws_region.current.region}.vpc-lattice"
}

data "aws_ssm_parameter" "al2023_ami" {
  count = var.enable_workload_instances ? 1 : 0
  name  = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

locals {
  name_prefix = "${var.project_name}-${var.environment}"

  # Extract 12-digit AWS account IDs from ram_principals (if any) alongside current account
  ram_account_ids = [
    for p in var.ram_principals : p if can(regex("^[0-9]{12}$", p))
  ]
  allowed_account_ids = distinct(concat([data.aws_caller_identity.current.account_id], local.ram_account_ids))

  # Default least-privilege endpoint policies scoped to Organization ID (if set) or allowed accounts
  default_endpoint_policies = {
    for k, cfg in {
      secretsmanager = {
        sid = "AllowAuthorizedSecretsManagerReads"
        actions = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret",
          "secretsmanager:ListSecrets",
          "secretsmanager:GetRandomPassword"
        ]
      }
      sqs = {
        sid = "AllowAuthorizedSQSOperations"
        actions = [
          "sqs:SendMessage",
          "sqs:SendMessageBatch",
          "sqs:ReceiveMessage",
          "sqs:DeleteMessage",
          "sqs:DeleteMessageBatch",
          "sqs:ChangeMessageVisibility",
          "sqs:GetQueueAttributes",
          "sqs:GetQueueUrl",
          "sqs:ListQueues"
        ]
      }
      ssm = {
        sid     = "AllowAuthorizedSSMOperations"
        actions = ["ssm:*"]
      }
      ssmmessages = {
        sid     = "AllowAuthorizedSSMMessagesOperations"
        actions = ["ssmmessages:*"]
      }
      ec2messages = {
        sid     = "AllowAuthorizedEC2MessagesOperations"
        actions = ["ec2messages:*"]
      }
      } : k => (
      var.organization_id != null
      ? jsonencode({
        Version = "2012-10-17"
        Statement = [
          {
            Sid       = cfg.sid
            Effect    = "Allow"
            Principal = "*"
            Action    = cfg.actions
            Resource  = "*"
            Condition = {
              StringEquals = {
                "aws:PrincipalOrgID" = var.organization_id
              }
            }
          }
        ]
      })
      : jsonencode({
        Version = "2012-10-17"
        Statement = [
          {
            Sid       = cfg.sid
            Effect    = "Allow"
            Principal = "*"
            Action    = cfg.actions
            Resource  = "*"
            Condition = {
              StringEquals = {
                "aws:PrincipalAccount" = local.allowed_account_ids
              }
            }
          }
        ]
      })
    )
  }

  all_vpc_ids = merge(
    { shared-services = module.shared_services_vpc.vpc_id },
    { for k, v in module.consumer_vpcs : k => v.vpc_id }
  )

  # Split Consumer VPCs by Lattice connection pattern (matches diagram):
  # - vpc_association: Consumer VPC 1 & 2 (Service network VPC association + Lattice-managed PHZ)
  # - service_network_endpoint: Consumer VPC 3 (Service network endpoint ENIs from VPC CIDR)
  vpc_association_consumers = {
    for k, v in var.consumer_vpcs : k => v
    if v.connection_type == "vpc_association"
  }

  service_network_endpoint_consumers = {
    for k, v in var.consumer_vpcs : k => v
    if v.connection_type == "service_network_endpoint"
  }

  # Resolved custom domains (e.g., secretsmanager.<region>.amazonaws.com)
  resolved_custom_domains = {
    for k, v in var.interface_endpoints : k => coalesce(
      v.custom_domain_name,
      "${coalesce(v.custom_domain_prefix, v.service_name_suffix)}.${data.aws_region.current.region}.amazonaws.com"
    )
  }

  default_specified_domains = values(local.resolved_custom_domains)

  # AWS VPC Lattice enforces a 40-character limit on Resource Gateway and Resource Configuration names
  short_project = length(split("-", var.project_name)) > 1 ? join("", [
    for w in split("-", var.project_name) : substr(w, 0, 1) if w != ""
  ]) : substr(var.project_name, 0, min(length(var.project_name), 8))

  lattice_short_prefix = lower(replace("${local.short_project}-${var.environment}", "/--+/", "-"))

  resource_gateway_name = length("${local.name_prefix}-rgw") <= 40 ? "${local.name_prefix}-rgw" : trimsuffix(substr("${local.lattice_short_prefix}-rgw", 0, 40), "-")

  resource_configuration_names = {
    for k, v in var.interface_endpoints : k => (
      length("${local.name_prefix}-${k}-rc") <= 40
      ? "${local.name_prefix}-${k}-rc"
      : trimsuffix(substr("${local.lattice_short_prefix}-${k}-rc", 0, 40), "-")
    )
  }
}

# ==============================================================================
# 1. Shared Services VPC (Hosts Interface VPC Endpoints & Resource Gateway)
# ==============================================================================
module "shared_services_vpc" {
  source = "./modules/vpc"

  vpc_name             = "${local.name_prefix}-shared-services-vpc"
  vpc_cidr             = var.shared_services_vpc.cidr
  azs                  = var.azs
  private_subnets      = var.shared_services_vpc.endpoint_subnets
  intra_subnets        = var.shared_services_vpc.resource_gateway_subnets
  create_igw           = false
  enable_nat_gateway   = false
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Role = "shared-services"
  }
}

# ==============================================================================
# 2. Consumer VPCs (1, 2, 3) - No local AWS service interface endpoints
# ==============================================================================
module "consumer_vpcs" {
  source   = "./modules/vpc"
  for_each = var.consumer_vpcs

  vpc_name             = "${local.name_prefix}-${each.key}"
  vpc_cidr             = each.value.cidr
  azs                  = var.azs
  private_subnets      = each.value.private_subnets
  create_igw           = false
  enable_nat_gateway   = false
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(
    {
      Role                  = "consumer"
      LatticeConnectionType = each.value.connection_type
    },
    each.value.account_label != null ? { AccountLabel = each.value.account_label } : {}
  )
}

# ==============================================================================
# 3. VPC Flow Logs (Auditability across Shared Services and Consumer VPCs)
# ==============================================================================
module "vpc_flow_logs" {
  source = "./modules/vpc-flow-logs"
  count  = var.enable_vpc_flow_logs ? 1 : 0

  name_prefix       = local.name_prefix
  vpc_ids           = local.all_vpc_ids
  retention_in_days = var.flow_logs_retention_days
  kms_key_id        = var.flow_logs_kms_key_id
}

# ==============================================================================
# 4. Shared Services Security Groups & Centralized Interface VPC Endpoints
# ==============================================================================
module "resource_gateway_sg" {
  source = "./modules/security-groups"

  name        = "${local.name_prefix}-lattice-rgw-sg"
  description = "Least-privilege security group for VPC Lattice Resource Gateway egress to centralized Interface VPC Endpoints"
  vpc_id      = module.shared_services_vpc.vpc_id

  # Resource Gateway initiates connections outbound to Interface VPC Endpoints; stateful return traffic is permitted
  ingress_rules = []

  egress_rules = [
    {
      description = "Allow HTTPS (443) from Resource Gateway to centralized Interface VPC Endpoint subnets"
      from_port   = 443
      to_port     = 443
      protocol    = "tcp"
      cidr_blocks = var.shared_services_vpc.endpoint_subnets
    }
  ]
}

module "endpoint_security_group" {
  source = "./modules/security-groups"

  name        = "${local.name_prefix}-central-vpce-sg"
  description = "Allow HTTPS (443) strictly from the VPC Lattice Resource Gateway to centralized Interface VPC Endpoints"
  vpc_id      = module.shared_services_vpc.vpc_id

  ingress_rules = [
    {
      description     = "Allow HTTPS from VPC Lattice Resource Gateway"
      from_port       = 443
      to_port         = 443
      protocol        = "tcp"
      security_groups = [module.resource_gateway_sg.id]
    }
  ]

  # Interface endpoints only terminate inbound TLS connections; no outbound initiation required
  egress_rules = []
}

module "vpc_endpoints" {
  source = "./modules/vpc-endpoints"

  name_prefix        = local.name_prefix
  vpc_id             = module.shared_services_vpc.vpc_id
  subnet_ids         = module.shared_services_vpc.private_subnets
  security_group_ids = [module.endpoint_security_group.id]

  endpoints = {
    for k, v in var.interface_endpoints : k => {
      service_name_suffix = v.service_name_suffix
      private_dns_enabled = false
      policy              = coalesce(v.custom_policy, lookup(local.default_endpoint_policies, k, null))
    }
  }
}

# ==============================================================================
# 5. VPC Lattice Resource Gateway & DNS-Based Resource Configurations
# ==============================================================================
module "vpc_lattice_resource_gateway" {
  source = "./modules/vpc-lattice-resource-gateway"

  name                   = local.resource_gateway_name
  vpc_id                 = module.shared_services_vpc.vpc_id
  subnet_ids             = module.shared_services_vpc.intra_subnets
  security_group_ids     = [module.resource_gateway_sg.id]
  ip_address_type        = var.resource_gateway_ip_address_type
  ipv4_addresses_per_eni = var.resource_gateway_ipv4_addresses_per_eni

  resource_configurations = {
    for k, v in var.interface_endpoints : k => {
      name               = local.resource_configuration_names[k]
      type               = "SINGLE"
      protocol           = v.protocol
      port_ranges        = v.port_ranges
      custom_domain_name = local.resolved_custom_domains[k]
      verify_domain      = v.verify_domain
      dns_resource = {
        domain_name     = module.vpc_endpoints.endpoints[k].regional_dns_name
        ip_address_type = "IPV4"
      }
    }
  }

  ram_principals                = var.ram_principals
  ram_allow_external_principals = var.ram_allow_external_principals
}

# ==============================================================================
# 6. Consumer VPC Security Groups for VPC Lattice Connections
# ==============================================================================
module "consumer_vpc_association_sgs" {
  source   = "./modules/security-groups"
  for_each = local.vpc_association_consumers

  name        = "${local.name_prefix}-${each.key}-lattice-assoc-sg"
  description = "Security group attached to VPC Lattice Service Network VPC Association for ${each.key}"
  vpc_id      = module.consumer_vpcs[each.key].vpc_id

  ingress_rules = [
    {
      description = "Allow HTTPS from ${each.key} workloads to VPC Lattice association"
      from_port   = 443
      to_port     = 443
      protocol    = "tcp"
      cidr_blocks = [each.value.cidr]
    }
  ]

  egress_rules = [
    {
      description     = "Allow HTTPS egress to AWS-managed VPC Lattice prefix list"
      from_port       = 443
      to_port         = 443
      protocol        = "tcp"
      prefix_list_ids = [data.aws_ec2_managed_prefix_list.vpc_lattice.id]
    }
  ]
}

module "service_network_endpoint_sgs" {
  source   = "./modules/security-groups"
  for_each = local.service_network_endpoint_consumers

  name        = "${local.name_prefix}-${each.key}-sn-vpce-sg"
  description = "Security group for VPC Lattice Service Network Endpoint in ${each.key} (local and optional external DX/VPN/cross-Region clients)"
  vpc_id      = module.consumer_vpcs[each.key].vpc_id

  ingress_rules = [
    {
      description = "Allow HTTPS from ${each.key} and authorized external client CIDRs to Service Network Endpoint"
      from_port   = 443
      to_port     = 443
      protocol    = "tcp"
      cidr_blocks = distinct(concat([each.value.cidr], each.value.external_client_cidrs))
    }
  ]

  # Service Network Endpoints terminate inbound TLS connections from local/hybrid clients
  egress_rules = []
}

# ==============================================================================
# 7. Amazon VPC Lattice Service Network & Consumer Connections
# ==============================================================================
module "vpc_lattice_service_network" {
  source = "./modules/vpc-lattice-service-network"

  name        = "${local.name_prefix}-service-network"
  auth_type   = var.service_network_auth_type
  auth_policy = var.service_network_auth_policy

  resource_configuration_associations = {
    for k, rc in module.vpc_lattice_resource_gateway.resource_configurations : k => {
      resource_configuration_id = rc.id
      private_dns_enabled       = true
    }
  }

  # Consumer VPC 1 & 2: Service network VPC association (Private hosted zone managed by VPC Lattice)
  vpc_associations = {
    for k, v in local.vpc_association_consumers : k => {
      vpc_id                        = module.consumer_vpcs[k].vpc_id
      security_group_ids            = [module.consumer_vpc_association_sgs[k].id]
      private_dns_enabled           = v.private_dns_enabled
      private_dns_preference        = v.private_dns_preference
      private_dns_specified_domains = length(v.private_dns_specified_domains) > 0 ? v.private_dns_specified_domains : local.default_specified_domains
    }
  }

  # Consumer VPC 3: Service network endpoint (ENI IPs from Consumer VPC CIDR for DX/VPN/cross-Region/multi-SN)
  service_network_endpoints = {
    for k, v in local.service_network_endpoint_consumers : k => {
      vpc_id                        = module.consumer_vpcs[k].vpc_id
      subnet_ids                    = module.consumer_vpcs[k].private_subnets
      security_group_ids            = [module.service_network_endpoint_sgs[k].id]
      private_dns_enabled           = v.private_dns_enabled
      private_dns_preference        = v.private_dns_preference
      private_dns_specified_domains = length(v.private_dns_specified_domains) > 0 ? v.private_dns_specified_domains : local.default_specified_domains
    }
  }

  enable_access_logs            = var.enable_lattice_access_logs
  service_network_log_type      = "RESOURCE"
  access_logs_retention_days    = var.lattice_access_logs_retention_days
  access_logs_kms_key_id        = var.lattice_access_logs_kms_key_id
  ram_principals                = var.ram_principals
  ram_allow_external_principals = var.ram_allow_external_principals
}

# ==============================================================================
# 8. Consumer Workload Instances (Optional representation of diagram workloads)
# ==============================================================================
resource "aws_iam_role" "workload" {
  count = var.enable_workload_instances ? 1 : 0

  name = "${local.name_prefix}-consumer-workload-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowEC2AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })
}

resource "aws_iam_role_policy" "workload_services" {
  count = var.enable_workload_instances ? 1 : 0

  name = "${local.name_prefix}-consumer-workload-policy"
  role = aws_iam_role.workload[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowSecretsManagerAndSQSAccess"
        Effect = "Allow"
        Action = [
          "secretsmanager:ListSecrets",
          "secretsmanager:DescribeSecret",
          "secretsmanager:GetSecretValue",
          "sqs:ListQueues",
          "sqs:GetQueueUrl",
          "sqs:GetQueueAttributes",
          "sqs:SendMessage",
          "sqs:ReceiveMessage",
          "sqs:DeleteMessage"
        ]
        Resource = "*"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "workload_ssm" {
  count = var.enable_workload_instances && var.enable_ssm_session_manager ? 1 : 0

  role       = aws_iam_role.workload[0].name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "workload" {
  count = var.enable_workload_instances ? 1 : 0

  name = "${local.name_prefix}-consumer-workload-profile"
  role = aws_iam_role.workload[0].name
}

module "workload_security_groups" {
  source   = "./modules/security-groups"
  for_each = var.enable_workload_instances ? var.consumer_vpcs : {}

  name        = "${local.name_prefix}-${each.key}-workload-sg"
  description = "Least-privilege security group for Consumer VPC workloads accessing centralized endpoints via VPC Lattice"
  vpc_id      = module.consumer_vpcs[each.key].vpc_id

  ingress_rules = []

  egress_rules = each.value.connection_type == "vpc_association" ? [
    {
      description     = "Allow HTTPS to AWS-managed VPC Lattice prefix list (Service Network VPC Association)"
      from_port       = 443
      to_port         = 443
      protocol        = "tcp"
      prefix_list_ids = [data.aws_ec2_managed_prefix_list.vpc_lattice.id]
      security_groups = []
    }
    ] : [
    {
      description     = "Allow HTTPS to Consumer VPC Service Network Endpoint ENIs"
      from_port       = 443
      to_port         = 443
      protocol        = "tcp"
      prefix_list_ids = []
      security_groups = [module.service_network_endpoint_sgs[each.key].id]
    }
  ]
}

module "consumer_workloads" {
  source   = "./modules/ec2"
  for_each = var.enable_workload_instances ? var.consumer_vpcs : {}

  name                        = "${local.name_prefix}-${each.key}-workload"
  ami                         = data.aws_ssm_parameter.al2023_ami[0].value
  instance_type               = var.workload_instance_type
  associate_public_ip_address = false
  subnet_id                   = module.consumer_vpcs[each.key].private_subnets[0]
  security_groups             = [module.workload_security_groups[each.key].id]
  iam_instance_profile        = aws_iam_instance_profile.workload[0].name

  tags = {
    ConsumerVPC           = each.key
    LatticeConnectionType = each.value.connection_type
  }
}
