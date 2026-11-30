output "project_a" {
  value = {
    project_id   = module.project_a.project_id
    cluster_name = module.project_a.cluster_name
    kms_key_arn  = module.project_a.kms_key_arn
    role_arn     = module.project_a.atlas_role_arn
  }
}

output "project_b" {
  value = {
    project_id   = module.project_b.project_id
    cluster_name = module.project_b.cluster_name
    kms_key_arn  = module.project_b.kms_key_arn
    role_arn     = module.project_b.atlas_role_arn
  }
}
