variable "name" {
  type        = string
  description = "Name of the Route 53 Profile"
}

variable "hosted_zone_arns" {
  type        = map(string)
  description = "Map of logical service names to Private Hosted Zone ARNs to attach to the Profile"
}

variable "consumer_vpc_ids" {
  type        = map(string)
  default     = {}
  description = "Map of consumer VPC keys to VPC IDs to associate with the Route 53 Profile"
}

variable "ram_principals" {
  type        = list(string)
  default     = []
  description = "List of AWS Account IDs, OU ARNs, or Organization ARNs to share the Route 53 Profile with via AWS RAM"
}

variable "ram_allow_external_principals" {
  type        = bool
  default     = false
  description = "Allow sharing with AWS accounts outside the AWS Organization"
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Additional tags applied to Route 53 Profile resources"
}
