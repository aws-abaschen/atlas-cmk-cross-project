data "aws_caller_identity" "current" {}

locals {
  atlas_region = upper(replace(var.aws_region, "-", "_"))
}

resource "mongodbatlas_project" "this" {
  name   = var.name
  org_id = var.atlas_org_id
}

# Atlas side of the IAM role trust.
resource "mongodbatlas_cloud_provider_access_setup" "this" {
  project_id    = mongodbatlas_project.this.id
  provider_name = "AWS"
}

data "aws_iam_policy_document" "atlas_trust" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = [mongodbatlas_cloud_provider_access_setup.this.aws_config[0].atlas_aws_account_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "sts:ExternalId"
      values   = [mongodbatlas_cloud_provider_access_setup.this.aws_config[0].atlas_assumed_role_external_id]
    }
  }
}

resource "aws_iam_role" "atlas" {
  name               = "${var.name}-atlas-kms"
  assume_role_policy = data.aws_iam_policy_document.atlas_trust.json
  tags               = var.tags
}

data "aws_iam_policy_document" "key" {
  statement {
    sid       = "AccountAdmin"
    actions   = ["kms:*"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
  }

  statement {
    sid       = "AtlasEncryptionAtRest"
    actions   = ["kms:Encrypt", "kms:Decrypt", "kms:DescribeKey"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = [aws_iam_role.atlas.arn]
    }
  }
}

resource "aws_kms_key" "atlas" {
  description         = "Atlas encryption at rest for ${var.name}"
  enable_key_rotation = true
  policy              = data.aws_iam_policy_document.key.json
  tags                = var.tags
}

resource "aws_kms_alias" "atlas" {
  name          = "alias/${var.name}-atlas"
  target_key_id = aws_kms_key.atlas.key_id
}

data "aws_iam_policy_document" "atlas_kms" {
  statement {
    actions   = ["kms:Encrypt", "kms:Decrypt", "kms:DescribeKey"]
    resources = [aws_kms_key.atlas.arn]
  }
}

resource "aws_iam_role_policy" "atlas_kms" {
  name   = "atlas-kms"
  role   = aws_iam_role.atlas.id
  policy = data.aws_iam_policy_document.atlas_kms.json
}

resource "mongodbatlas_cloud_provider_access_authorization" "this" {
  project_id = mongodbatlas_project.this.id
  role_id    = mongodbatlas_cloud_provider_access_setup.this.role_id

  aws {
    iam_assumed_role_arn = aws_iam_role.atlas.arn
  }

  depends_on = [aws_iam_role_policy.atlas_kms]
}

resource "mongodbatlas_encryption_at_rest" "this" {
  project_id = mongodbatlas_project.this.id

  aws_kms_config {
    enabled                = true
    customer_master_key_id = aws_kms_key.atlas.key_id
    region                 = local.atlas_region
    role_id                = mongodbatlas_cloud_provider_access_authorization.this.role_id
  }
}

resource "mongodbatlas_advanced_cluster" "this" {
  count = var.create_cluster ? 1 : 0

  project_id                  = mongodbatlas_project.this.id
  name                        = var.name
  cluster_type                = "REPLICASET"
  backup_enabled              = true
  encryption_at_rest_provider = "AWS"

  replication_specs = [{
    region_configs = [{
      provider_name = "AWS"
      region_name   = local.atlas_region
      priority      = 7
      electable_specs = {
        instance_size = var.cluster_instance_size
        node_count    = 3
      }
    }]
  }]

  depends_on = [mongodbatlas_encryption_at_rest.this]
}
