variable "name_prefix" {
  type        = string
  description = "Prefix for naming VPC endpoints"
}

variable "vpc_id" {
  type        = string
  description = "Shared Services VPC ID where centralized interface endpoints are deployed"
}

variable "subnet_ids" {
  type        = list(string)
  description = "Multi-AZ subnet IDs in the Shared Services VPC for interface endpoint ENIs"
}

variable "security_group_ids" {
  type        = list(string)
  description = "Security group IDs attached to the centralized interface endpoints"
}

variable "endpoints" {
  type = map(object({
    service_name        = optional(string)
    service_name_suffix = optional(string)
    private_dns_enabled = optional(bool, false)
    ip_address_type     = optional(string, "ipv4")
    policy              = optional(string)
  }))
  description = "Map of centralized Interface VPC endpoints to create"

  validation {
    condition = alltrue([
      for k, v in var.endpoints : v.service_name != null || v.service_name_suffix != null
    ])
    error_message = "Each endpoint must specify either service_name or service_name_suffix."
  }
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Additional tags applied to VPC endpoints"
}
