variable "shared_services_vpc_id" {
  type        = string
  description = "Shared Services VPC ID initially associated with each Private Hosted Zone"
}

variable "zones" {
  type = map(object({
    domain_name             = string
    endpoint_dns_name       = string
    endpoint_hosted_zone_id = string
    create_wildcard_record  = optional(bool, false)
  }))
  description = "Map of Private Hosted Zones and Alias targets pointing to centralized interface endpoints"
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Additional tags applied to Private Hosted Zones"
}
