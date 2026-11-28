variable "name" {
  type        = string
  description = "Name for the Transit Gateway"
}

variable "description" {
  type        = string
  default     = "Centralized PrivateLink Routing Hub Transit Gateway"
  description = "Description for the Transit Gateway"
}

variable "amazon_side_asn" {
  type        = number
  default     = 64512
  description = "Private Autonomous System Number (ASN) for the Amazon side of the Transit Gateway"
}

variable "auto_accept_shared_attachments" {
  type        = string
  default     = "enable"
  description = "Whether resource attachment requests from RAM-shared accounts are automatically accepted (enable/disable)"
}

variable "shared_services_attachment" {
  type = object({
    vpc_id     = string
    subnet_ids = list(string)
    name       = optional(string)
  })
  description = "Shared Services VPC attachment hosting centralized PrivateLink interface endpoints"
}

variable "consumer_attachments" {
  type = map(object({
    vpc_id     = string
    subnet_ids = list(string)
    name       = optional(string)
  }))
  default     = {}
  description = "Map of Consumer VPC attachments keyed by logical VPC name"
}

variable "enable_consumer_to_consumer_routing" {
  type        = bool
  default     = false
  description = "Allow lateral routing between Consumer VPCs (keep false for strict hub-and-spoke isolation)"
}

variable "ram_principals" {
  type        = list(string)
  default     = []
  description = "List of AWS Account IDs, OU ARNs, or Organization ARNs to share the Transit Gateway with via AWS RAM"
}

variable "ram_allow_external_principals" {
  type        = bool
  default     = false
  description = "Allow sharing with AWS accounts outside the AWS Organization"
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Additional tags applied to Transit Gateway resources"
}
