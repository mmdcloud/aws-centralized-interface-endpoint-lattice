variable "name" {
  type        = string
  description = "Name of the Amazon VPC Lattice Service Network (3-63 lowercase alphanumeric characters or hyphens)"

  validation {
    condition     = length(var.name) >= 3 && length(var.name) <= 63 && can(regex("^[a-z0-9](-?[a-z0-9])*$", var.name))
    error_message = "Service Network name must be 3-63 characters, lowercase alphanumeric or single hyphens, starting and ending with a letter or digit."
  }
}

variable "auth_type" {
  type        = string
  default     = "NONE"
  description = "Authentication type for the VPC Lattice Service Network (NONE or AWS_IAM; note IAM auth policies do not apply to TCP Resource Configurations)"

  validation {
    condition     = contains(["NONE", "AWS_IAM"], var.auth_type)
    error_message = "auth_type must be either NONE or AWS_IAM."
  }
}

variable "auth_policy" {
  type        = string
  default     = null
  description = "Optional JSON IAM auth policy applied when auth_type is AWS_IAM"
}

variable "resource_configuration_associations" {
  type = map(object({
    resource_configuration_id = string
    private_dns_enabled       = optional(bool, true)
  }))
  default     = {}
  description = "Map of Resource Configurations to associate with the VPC Lattice Service Network"
}

variable "vpc_associations" {
  type = map(object({
    vpc_id                        = string
    security_group_ids            = list(string)
    private_dns_enabled           = optional(bool, true)
    private_dns_preference        = optional(string, "SPECIFIED_DOMAINS_ONLY")
    private_dns_specified_domains = optional(list(string), [])
  }))
  default     = {}
  description = "Map of Consumer VPCs connected via Service Network VPC Association (Lattice manages the Private Hosted Zone)"

  validation {
    condition = alltrue([
      for k, v in var.vpc_associations : contains([
        "ALL_DOMAINS",
        "VERIFIED_DOMAINS_ONLY",
        "VERIFIED_DOMAINS_AND_SPECIFIED_DOMAINS",
        "SPECIFIED_DOMAINS_ONLY"
      ], v.private_dns_preference)
    ])
    error_message = "private_dns_preference must be one of ALL_DOMAINS, VERIFIED_DOMAINS_ONLY, VERIFIED_DOMAINS_AND_SPECIFIED_DOMAINS, or SPECIFIED_DOMAINS_ONLY."
  }
}

variable "service_network_endpoints" {
  type = map(object({
    vpc_id                        = string
    subnet_ids                    = list(string)
    security_group_ids            = list(string)
    private_dns_enabled           = optional(bool, true)
    private_dns_preference        = optional(string, "SPECIFIED_DOMAINS_ONLY")
    private_dns_specified_domains = optional(list(string), [])
  }))
  default     = {}
  description = "Map of Consumer VPCs connected via a Service Network VPC Endpoint (PrivateLink ENIs using the VPC's own CIDR for DX/VPN/cross-Region or multi-SN VPCs)"

  validation {
    condition = alltrue([
      for k, v in var.service_network_endpoints : contains([
        "ALL_DOMAINS",
        "VERIFIED_DOMAINS_ONLY",
        "VERIFIED_DOMAINS_AND_SPECIFIED_DOMAINS",
        "SPECIFIED_DOMAINS_ONLY"
      ], v.private_dns_preference)
    ])
    error_message = "private_dns_preference must be one of ALL_DOMAINS, VERIFIED_DOMAINS_ONLY, VERIFIED_DOMAINS_AND_SPECIFIED_DOMAINS, or SPECIFIED_DOMAINS_ONLY."
  }
}

variable "enable_access_logs" {
  type        = bool
  default     = true
  description = "Enable VPC Lattice Service Network access logs to CloudWatch Logs"
}

variable "service_network_log_type" {
  type        = string
  default     = "RESOURCE"
  description = "Type of access logs for the Service Network (RESOURCE for resource configurations, or SERVICE)"

  validation {
    condition     = contains(["RESOURCE", "SERVICE"], var.service_network_log_type)
    error_message = "service_network_log_type must be either RESOURCE or SERVICE."
  }
}

variable "access_logs_retention_days" {
  type        = number
  default     = 30
  description = "CloudWatch Log Group retention period (in days) for VPC Lattice access logs"
}

variable "access_logs_kms_key_id" {
  type        = string
  default     = null
  description = "Optional KMS Key ARN for encrypting VPC Lattice access logs CloudWatch Log Group"
}

variable "ram_principals" {
  type        = list(string)
  default     = []
  description = "AWS Organization ARN, OU ARNs, or 12-digit Account IDs to share the VPC Lattice Service Network with via AWS RAM"
}

variable "ram_allow_external_principals" {
  type        = bool
  default     = false
  description = "Allow sharing the VPC Lattice Service Network with AWS accounts outside your AWS Organization"
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Additional tags applied to VPC Lattice Service Network resources"
}
