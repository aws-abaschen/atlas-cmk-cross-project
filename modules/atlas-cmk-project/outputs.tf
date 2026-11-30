output "project_id" {
  value = mongodbatlas_project.this.id
}

output "cluster_name" {
  value = try(mongodbatlas_advanced_cluster.this[0].name, null)
}

output "kms_key_arn" {
  value = aws_kms_key.atlas.arn
}

output "kms_key_id" {
  value = aws_kms_key.atlas.key_id
}

output "atlas_role_arn" {
  value = aws_iam_role.atlas.arn
}

output "atlas_role_name" {
  value = aws_iam_role.atlas.name
}
