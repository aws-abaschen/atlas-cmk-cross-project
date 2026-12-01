variable "atlas_org_id" {
  description = "Atlas organization ID."
  type        = string
}

variable "aws_region" {
  description = "Region for both CMKs. Cross-project restore needs both keys in the same region."
  type        = string
  default     = "eu-central-1"
}

variable "account_a_id" {
  description = "AWS account ID for project A."
  type        = string
}

variable "account_b_id" {
  description = "AWS account ID for project B."
  type        = string
}

variable "deploy_role_name" {
  description = "Role Terraform assumes in each account."
  type        = string
  default     = "OrganizationAccountAccessRole"
}

variable "project_a_name" {
  type    = string
  default = "project-a"
}

variable "project_b_name" {
  type    = string
  default = "project-b"
}

variable "create_clusters" {
  type    = bool
  default = true
}

variable "cluster_instance_size" {
  type    = string
  default = "M10"
}

variable "tags" {
  type    = map(string)
  default = { ManagedBy = "terraform" }
}

variable "require_private_networking" {
  description = "Have Atlas reach KMS over AWS PrivateLink."
  type        = bool
  default     = false
}

variable "key_a_allowed_vpce_ids" {
  description = "Interface endpoints allowed on key A. Must include project B's Atlas KMS endpoint for A to B restores."
  type        = list(string)
  default     = []
}

variable "key_b_allowed_vpce_ids" {
  description = "Interface endpoints allowed on key B."
  type        = list(string)
  default     = []
}
