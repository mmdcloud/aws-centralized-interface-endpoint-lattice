variable "name_prefix" {
  type        = string
  description = "Prefix for naming Flow Log resources"
}

variable "vpc_ids" {
  type        = map(string)
  description = "Map of logical VPC names to VPC IDs for enabling VPC Flow Logs"
}

variable "traffic_type" {
  type        = string
  default     = "ALL"
  description = "Type of traffic to capture (ACCEPT, REJECT, or ALL)"
}

variable "retention_in_days" {
  type        = number
  default     = 30
  description = "CloudWatch Log Group retention in days"
}

variable "max_aggregation_interval" {
  type        = number
  default     = 60
  description = "Maximum interval of time during which a flow of packets is captured (60 or 600 seconds)"
}

variable "kms_key_id" {
  type        = string
  default     = null
  description = "Optional KMS Key ARN for encrypting Flow Log CloudWatch Log Groups"
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Additional tags applied to VPC Flow Log resources"
}
