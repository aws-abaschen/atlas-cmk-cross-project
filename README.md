# atlas-cmk-cross-project

Two AWS accounts, two Atlas projects, each encrypted at rest with its own CMK.
Snapshots can be restored across projects in both directions.

## What it creates

Per project (`modules/atlas-cmk-project`):

- Atlas project
- IAM role trusted by Atlas (cloud provider access)
- KMS CMK used for Atlas encryption at rest
- Optional M10+ cluster with backups and `encryption_at_rest_provider = "AWS"`

Cross-project (root `main.tf`):

- KMS grant on key B for role A, and on key A for role B (`Decrypt`, `DescribeKey`)
- Matching IAM policies on each role

Atlas uses the **target** project's role to read the **source** snapshot key.
Without these grants, the restore fails on `kms:DescribeKey`.

## Requirements

- Both CMKs in the same region.
- Target cluster M10+ with encryption at rest enabled.
- Project Owner on the target project to run the restore.
- Source key must stay enabled.

## Usage

```sh
export MONGODB_ATLAS_CLIENT_ID=...
export MONGODB_ATLAS_CLIENT_SECRET=...
# AWS credentials able to assume deploy_role_name in both accounts.

cp terraform.tfvars.example terraform.tfvars
terraform init
terraform apply
```
