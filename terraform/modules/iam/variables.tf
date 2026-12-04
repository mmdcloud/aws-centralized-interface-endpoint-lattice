variable "role_name" {
  type        = string
  description = "Name of the IAM role"
}

variable "role_description" {
  type        = string
  default     = null
  description = "Description of the IAM role"
}

variable "assume_role_policy" {
  type        = string
  description = "JSON assume role trust policy document"
}

variable "policy_name" {
  type        = string
  default     = null
  description = "Name of the custom IAM policy (defaults to <role_name>-policy when policy is provided)"
}

variable "policy_description" {
  type        = string
  default     = null
  description = "Description of the custom IAM policy"
}

variable "policy" {
  type        = string
  default     = null
  description = "Optional JSON IAM policy document to create and attach to the role"
}

variable "additional_policy_arns" {
  type        = list(string)
  default     = []
  description = "List of existing IAM policy ARNs (e.g., AWS managed policies) to attach to the role"
}

variable "create_instance_profile" {
  type        = bool
  default     = false
  description = "Whether to create an EC2 IAM instance profile for this role"
}

variable "instance_profile_name" {
  type        = string
  default     = null
  description = "Name of the IAM instance profile (defaults to role_name when create_instance_profile is true)"
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Tags applied to IAM resources"
}
