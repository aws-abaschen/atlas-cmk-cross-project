module "project_a" {
  source    = "./modules/atlas-cmk-project"
  providers = { aws = aws.a }

  name                       = var.project_a_name
  atlas_org_id               = var.atlas_org_id
  aws_region                 = var.aws_region
  create_cluster             = var.create_clusters
  cluster_instance_size      = var.cluster_instance_size
  require_private_networking = var.require_private_networking
  allowed_vpce_ids           = var.key_a_allowed_vpce_ids
  tags                       = var.tags
}

module "project_b" {
  source    = "./modules/atlas-cmk-project"
  providers = { aws = aws.b }

  name                       = var.project_b_name
  atlas_org_id               = var.atlas_org_id
  aws_region                 = var.aws_region
  create_cluster             = var.create_clusters
  cluster_instance_size      = var.cluster_instance_size
  require_private_networking = var.require_private_networking
  allowed_vpce_ids           = var.key_b_allowed_vpce_ids
  tags                       = var.tags
}

# Cross-project restore: Atlas uses the TARGET project's role to read the
# SOURCE snapshot key. Each role gets DescribeKey + Encrypt + Decrypt on the peer key.
# Cross-account KMS needs both a resource-side grant and an IAM policy.

# B -> A restore: role A on key B.
resource "aws_kms_grant" "role_a_on_key_b" {
  provider          = aws.b
  name              = "atlas-restore-${var.project_a_name}"
  key_id            = module.project_b.kms_key_arn
  grantee_principal = module.project_a.atlas_role_arn
  operations        = ["Encrypt", "Decrypt", "DescribeKey"]
}

resource "aws_iam_role_policy" "role_a_on_key_b" {
  provider = aws.a
  name     = "atlas-restore-from-${var.project_b_name}"
  role     = module.project_a.atlas_role_name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["kms:Encrypt", "kms:Decrypt", "kms:DescribeKey"]
      Resource = module.project_b.kms_key_arn
    }]
  })
}

# A -> B restore: role B on key A.
resource "aws_kms_grant" "role_b_on_key_a" {
  provider          = aws.a
  name              = "atlas-restore-${var.project_b_name}"
  key_id            = module.project_a.kms_key_arn
  grantee_principal = module.project_b.atlas_role_arn
  operations        = ["Encrypt", "Decrypt", "DescribeKey"]
}

resource "aws_iam_role_policy" "role_b_on_key_a" {
  provider = aws.b
  name     = "atlas-restore-from-${var.project_a_name}"
  role     = module.project_b.atlas_role_name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["kms:Encrypt", "kms:Decrypt", "kms:DescribeKey"]
      Resource = module.project_a.kms_key_arn
    }]
  })
}
