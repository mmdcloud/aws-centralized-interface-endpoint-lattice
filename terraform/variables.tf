variable "region" {
  type        = string
  description = "Primary AWS Region where the Shared Services VPC, VPC Lattice Service Network, and Consumer VPCs are deployed"
  default     = "us-east-1"
}

variable "project_name" {
  type        = string
  description = "Project prefix used for resource naming"
  default     = "centralized-privatelink"
}

variable "environment" {
  type        = string
  description = "Deployment environment name (e.g., prod, staging, dev)"
  default     = "prod"
}

variable "azs" {
  type        = list(string)
  description = "Availability Zones used across Shared Services and Consumer VPCs"
  default     = ["us-east-1a", "us-east-1b", "us-east-1c"]
}

# ----------------------------------------------------------------------
# Shared Services VPC
# ----------------------------------------------------------------------
variable "shared_services_vpc" {
  type = object({
    cidr                     = string
    endpoint_subnets         = list(string)
    resource_gateway_subnets = list(string)
  })
  description = "Network configuration for the Shared Services VPC hosting centralized Interface VPC Endpoints and the VPC Lattice Resource Gateway"
  default = {
    cidr                     = "10.0.0.0/16"
    endpoint_subnets         = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
    resource_gateway_subnets = ["10.0.101.0/24", "10.0.102.0/24", "10.0.103.0/24"]
  }

  validation {
    condition = alltrue([
      for cidr in var.shared_services_vpc.resource_gateway_subnets :
      tonumber(split("/", cidr)[1]) <= 27
    ])
    error_message = "Each resource_gateway_subnets CIDR must be /27 or larger (AWS reserves 5 IPs per subnet, and VPC Lattice Resource Gateway requires at least 16 usable IPv4 addresses per subnet)."
  }
}

# ----------------------------------------------------------------------
# Consumer VPCs (1, 2 via VPC Association; 3 via Service Network Endpoint)
# ----------------------------------------------------------------------
variable "consumer_vpcs" {
  type = map(object({
    cidr                          = string
    private_subnets               = list(string)
    connection_type               = optional(string, "vpc_association")
    private_dns_enabled           = optional(bool, true)
    private_dns_preference        = optional(string, "SPECIFIED_DOMAINS_ONLY")
    private_dns_specified_domains = optional(list(string), [])
    external_client_cidrs         = optional(list(string), [])
    account_label                 = optional(string)
  }))
  description = "Map of Consumer VPCs connected to the VPC Lattice Service Network via either Service Network VPC Association or Service Network Endpoint"

  validation {
    condition = alltrue([
      for k, v in var.consumer_vpcs : contains(["vpc_association", "service_network_endpoint"], v.connection_type)
    ])
    error_message = "Each consumer VPC connection_type must be either 'vpc_association' or 'service_network_endpoint'."
  }

  default = {
    consumer-vpc-1 = {
      cidr            = "10.1.0.0/16"
      private_subnets = ["10.1.4.0/24", "10.1.5.0/24", "10.1.6.0/24"]
      connection_type = "vpc_association"
      account_label   = "Consumer VPC 1"
    }
    consumer-vpc-2 = {
      cidr            = "10.2.0.0/16"
      private_subnets = ["10.2.4.0/24", "10.2.5.0/24", "10.2.6.0/24"]
      connection_type = "vpc_association"
      account_label   = "Consumer VPC 2"
    }
    consumer-vpc-3 = {
      cidr                  = "10.3.0.0/16"
      private_subnets       = ["10.3.4.0/24", "10.3.5.0/24", "10.3.6.0/24"]
      connection_type       = "service_network_endpoint"
      external_client_cidrs = []
      account_label         = "Consumer VPC 3"
    }
  }
}

# ----------------------------------------------------------------------
# Centralized Interface VPC Endpoints & Resource Configurations
# ----------------------------------------------------------------------
variable "interface_endpoints" {
  type = map(object({
    service_name_suffix  = string
    custom_domain_prefix = optional(string)
    custom_domain_name   = optional(string)
    port_ranges          = optional(list(string), ["443"])
    protocol             = optional(string, "TCP")
    verify_domain        = optional(bool, false)
    custom_policy        = optional(string)
  }))
  description = "Centralized Interface VPC Endpoints in the Shared Services VPC exposed through DNS-based VPC Lattice Resource Configurations"
  default = {
    secretsmanager = {
      service_name_suffix  = "secretsmanager"
      custom_domain_prefix = "secretsmanager"
      port_ranges          = ["443"]
      protocol             = "TCP"
      verify_domain        = false
    }
    ssm = {
      service_name_suffix  = "ssm"
      custom_domain_prefix = "ssm"
      port_ranges          = ["443"]
      protocol             = "TCP"
      verify_domain        = false
    }
    ssmmessages = {
      service_name_suffix  = "ssmmessages"
      custom_domain_prefix = "ssmmessages"
      port_ranges          = ["443"]
      protocol             = "TCP"
      verify_domain        = false
    }
    ec2messages = {
      service_name_suffix  = "ec2messages"
      custom_domain_prefix = "ec2messages"
      port_ranges          = ["443"]
      protocol             = "TCP"
      verify_domain        = false
    }
  }
}

# ----------------------------------------------------------------------
# Amazon VPC Lattice Configuration
# ----------------------------------------------------------------------
variable "resource_gateway_ip_address_type" {
  type        = string
  description = "IP address type for the VPC Lattice Resource Gateway (IPV4, IPV6, or DUALSTACK)"
  default     = "IPV4"
}

variable "resource_gateway_ipv4_addresses_per_eni" {
  type        = number
  description = "Number of IPv4 addresses allocated per Resource Gateway ENI"
  default     = 16
}

variable "service_network_auth_type" {
  type        = string
  description = "Authentication type for the VPC Lattice Service Network (NONE or AWS_IAM)"
  default     = "NONE"
}

variable "service_network_auth_policy" {
  type        = string
  description = "Optional JSON IAM auth policy for the VPC Lattice Service Network when auth_type is AWS_IAM"
  default     = null
}

variable "enable_lattice_access_logs" {
  type        = bool
  description = "Enable VPC Lattice Service Network access logs to CloudWatch Logs"
  default     = true
}

variable "lattice_access_logs_retention_days" {
  type        = number
  description = "CloudWatch Log Group retention period (in days) for VPC Lattice access logs"
  default     = 30
}

variable "lattice_access_logs_kms_key_id" {
  type        = string
  description = "Optional KMS Key ARN for encrypting VPC Lattice access logs CloudWatch Log Group"
  default     = null
}

# ----------------------------------------------------------------------
# Multi-Account Governance (AWS RAM & Endpoint Policies)
# ----------------------------------------------------------------------
variable "ram_principals" {
  type        = list(string)
  description = "AWS Organization ARN, OU ARNs, or 12-digit Account IDs to share the VPC Lattice Service Network and Resource Configurations with via RAM"
  default     = []
}

variable "ram_allow_external_principals" {
  type        = bool
  description = "Allow sharing RAM resources with AWS accounts outside your AWS Organization"
  default     = false
}

variable "organization_id" {
  type        = string
  description = "Optional AWS Organization ID (e.g., o-xxxxxxxxxx) used to scope centralized VPC Endpoint policies via aws:PrincipalOrgID"
  default     = null
}

# ----------------------------------------------------------------------
# Observability (VPC Flow Logs)
# ----------------------------------------------------------------------
variable "enable_vpc_flow_logs" {
  type        = bool
  description = "Enable VPC Flow Logs to CloudWatch Logs for Shared Services and Consumer VPCs"
  default     = true
}

variable "flow_logs_retention_days" {
  type        = number
  description = "CloudWatch Log Group retention period (in days) for VPC Flow Logs"
  default     = 30
}

variable "flow_logs_kms_key_id" {
  type        = string
  description = "Optional KMS Key ARN for encrypting VPC Flow Logs CloudWatch Log Groups"
  default     = null
}

# ----------------------------------------------------------------------
# Consumer Workload Instances (Optional representation of diagram workloads)
# ----------------------------------------------------------------------
variable "enable_workload_instances" {
  type        = bool
  description = "Deploy lightweight workload EC2 instances in Consumer VPCs to represent/validate centralized endpoint access via VPC Lattice"
  default     = true
}

variable "workload_instance_type" {
  type        = string
  description = "EC2 instance type for Consumer VPC workload instances"
  default     = "t3.micro"
}

variable "enable_ssm_session_manager" {
  type        = bool
  description = "Attach AmazonSSMManagedInstanceCore to consumer workload instances for AWS Systems Manager Session Manager access via centralized SSM endpoints"
  default     = true
}

variable "tags" {
  type        = map(string)
  description = "Additional user-defined tags applied via provider default_tags"
  default     = {}
}
