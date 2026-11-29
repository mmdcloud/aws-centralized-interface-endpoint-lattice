variable "name" {
  type        = string
  description = "Name of the VPC Lattice Resource Gateway (3-40 lowercase alphanumeric characters or hyphens)"

  validation {
    condition     = length(var.name) >= 3 && length(var.name) <= 40 && can(regex("^[a-z0-9](-?[a-z0-9])*$", var.name))
    error_message = "Resource Gateway name must be 3-40 characters, lowercase alphanumeric or single hyphens, starting and ending with a letter or digit."
  }
}

variable "vpc_id" {
  type        = string
  description = "VPC ID where the Resource Gateway is deployed (Shared Services VPC)"
}

variable "subnet_ids" {
  type        = list(string)
  description = "Multi-AZ subnet IDs in the Shared Services VPC for Resource Gateway ENIs (must share at least one AZ with target Interface VPC Endpoints)"
}

variable "security_group_ids" {
  type        = list(string)
  description = "Security group IDs attached to the Resource Gateway ENIs"
}

variable "ip_address_type" {
  type        = string
  default     = "IPV4"
  description = "IP address type for the Resource Gateway (IPV4, IPV6, or DUALSTACK)"

  validation {
    condition     = contains(["IPV4", "IPV6", "DUALSTACK"], var.ip_address_type)
    error_message = "ip_address_type must be one of IPV4, IPV6, or DUALSTACK."
  }
}

variable "ipv4_addresses_per_eni" {
  type        = number
  default     = 16
  description = "Number of IPv4 addresses per ENI for the Resource Gateway (applicable for IPV4 and DUALSTACK)"

  validation {
    condition     = var.ipv4_addresses_per_eni >= 1 && var.ipv4_addresses_per_eni <= 62
    error_message = "ipv4_addresses_per_eni must be between 1 and 62."
  }
}

variable "resource_configurations" {
  type = map(object({
    name                                           = string
    type                                           = optional(string, "SINGLE")
    protocol                                       = optional(string, "TCP")
    port_ranges                                    = optional(list(string), ["443"])
    custom_domain_name                             = optional(string)
    domain_verification_id                         = optional(string)
    verify_domain                                  = optional(bool, false)
    allow_association_to_shareable_service_network = optional(bool, true)
    dns_resource = optional(object({
      domain_name     = string
      ip_address_type = optional(string, "IPV4")
    }))
    ip_resource = optional(object({
      ip_address = string
    }))
  }))
  description = "Map of VPC Lattice Resource Configurations backed by this Resource Gateway (e.g., DNS-based configurations targeting centralized Interface VPC Endpoints)"

  validation {
    condition = alltrue([
      for k, v in var.resource_configurations :
      length(v.name) >= 3 && length(v.name) <= 40 && can(regex("^[a-z0-9](-?[a-z0-9])*$", v.name))
    ])
    error_message = "Each resource configuration name must be 3-40 characters, lowercase alphanumeric or single hyphens, starting and ending with a letter or digit."
  }

  validation {
    condition = alltrue([
      for k, v in var.resource_configurations :
      (v.dns_resource != null && v.ip_resource == null) || (v.dns_resource == null && v.ip_resource != null)
    ])
    error_message = "Each resource configuration must specify exactly one of dns_resource or ip_resource."
  }
}

variable "ram_principals" {
  type        = list(string)
  default     = []
  description = "AWS Organization ARN, OU ARNs, or 12-digit Account IDs to share Resource Configurations with via AWS RAM"
}

variable "ram_allow_external_principals" {
  type        = bool
  default     = false
  description = "Allow sharing Resource Configurations with AWS accounts outside your AWS Organization"
}

variable "share_resource_configurations" {
  type        = bool
  default     = true
  description = "Whether to share Resource Configurations via AWS RAM when ram_principals is non-empty"
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Additional tags applied to Resource Gateway and Resource Configuration resources"
}
