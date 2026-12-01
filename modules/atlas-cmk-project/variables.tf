variable "name" {
  description = "Name used for the Atlas project and AWS resources."
  type        = string
}

variable "atlas_org_id" {
  description = "Atlas organization ID."
  type        = string
}

variable "aws_region" {
  description = "AWS region of the CMK. Must match the peer project region for cross-project restores."
  type        = string
}

variable "create_cluster" {
  description = "Create an M10+ cluster encrypted with the CMK."
  type        = bool
  default     = true
}

variable "cluster_instance_size" {
  description = "Atlas instance size. Encryption at rest requires M10 or higher."
  type        = string
  default     = "M10"
}

variable "tags" {
  description = "Tags applied to AWS resources."
  type        = map(string)
  default     = {}
}

variable "require_private_networking" {
  description = "Have Atlas reach KMS over AWS PrivateLink."
  type        = bool
  default     = false
}

variable "allowed_vpce_ids" {
  description = "When set, the key refuses cryptographic calls that do not come through one of these interface endpoints."
  type        = list(string)
  default     = []
}
