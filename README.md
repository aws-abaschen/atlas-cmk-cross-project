# atlas-cmk-cross-project

Restore a MongoDB Atlas snapshot from one project into another when each project is encrypted at rest with **its own
customer managed key (CMK), in its own AWS account**.

| | Account A (source) | Account B (target) |
| --- | --- | --- |
| Atlas project | `project-a`, owns the snapshot | `project-b`, owns the cluster you restore into |
| KMS key | key A | key B |
| IAM role trusted by Atlas | role A | role B |

During the restore, Atlas uses **role B on key A**. Tested from A to B and from B to A on 2026-12-01 (MongoDB 9.0.7,
M10, `eu-west-1`).

## What each account needs

### Account A (source)

| # | Piece | Why |
| --- | --- | --- |
| A1 | KMS key A. Key policy: `kms:*` for the account root, and `Encrypt`, `Decrypt`, `DescribeKey` for role A | Encrypts cluster A and its snapshots |
| A2 | Role A, trusted by the Atlas AWS account with Atlas's external ID | Atlas assumes it for project A |
| A3 | IAM policy on role A: `kms:Encrypt`, `kms:Decrypt`, `kms:DescribeKey` on key A | Normal encryption at rest |
| A4 | Atlas project A: encryption at rest with key A **by ARN** and role A | The snapshot records this identifier |
| **A5** | **KMS grant on key A to role B: `Encrypt`, `Decrypt`, `DescribeKey`** | Resource side of the cross-account access |

### Account B (target)

| # | Piece | Why |
| --- | --- | --- |
| B1 | KMS key B. Key policy: `kms:*` for the account root, and `Encrypt`, `Decrypt`, `DescribeKey` for role B | Encrypts cluster B |
| B2 | Role B, trusted by the Atlas AWS account with Atlas's external ID | Atlas assumes it for project B |
| B3 | IAM policy on role B: `kms:Encrypt`, `kms:Decrypt`, `kms:DescribeKey` on key B | Normal encryption at rest |
| B4 | Atlas project B: encryption at rest with key B **by ARN** and role B | The target must use the same encryption provider |
| B5 | Cluster B, M10 or larger, `encryption_at_rest_provider = "AWS"` | Restore target; the restore replaces its data |
| **B6** | **IAM policy on role B: `kms:Encrypt`, `kms:Decrypt`, `kms:DescribeKey` on key A's ARN** | Identity side of the cross-account access |

A1–A4 and B1–B5 are ordinary Atlas encryption at rest ([`modules/atlas-cmk-project`](modules/atlas-cmk-project)).
**A5 and B6 are what makes the cross-project restore work** (root [`main.tf`](main.tf)). This repository sets up both;
the grant and the policy were not tested separately.

### A5 and B6 in Terraform

```hcl
# Account A: let role B use key A.
resource "aws_kms_grant" "role_b_on_key_a" {
  provider          = aws.a
  name              = "atlas-restore-project-b"
  key_id            = module.project_a.kms_key_arn
  grantee_principal = module.project_b.atlas_role_arn
  operations        = ["Encrypt", "Decrypt", "DescribeKey"]
}

# Account B: let role B call KMS on key A.
resource "aws_iam_role_policy" "role_b_on_key_a" {
  provider = aws.b
  name     = "atlas-restore-from-project-a"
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
```

The repository also creates the mirror pair (`role_a_on_key_b`) for restores from B to A. If you only restore from A to
B, delete those two resources. That reduced setup has not been run, but the A to B restore only used role B on key A.

## Two things that are easy to get wrong

Both fail with the same Atlas error, before any data moves:

```
400 INVALID_SNAPSHOT_RESTORE_ENCRYPTION
Encryption settings of target cluster and source snapshot are different.
```

1. **Give Atlas the key ARN, not the key ID.** With a bare ID, role B looks for key A in account B:
   `DescribeKey` → `NotFoundException: Key 'arn:aws:kms:eu-west-1:<account B>:key/<key A id>' does not exist`.
   In Terraform: `customer_master_key_id = aws_kms_key.atlas.arn`. Snapshots keep the identifier they were taken with,
   so take a new one after changing it.
2. **Allow `Encrypt` as well as `Decrypt` and `DescribeKey`.** Before accepting the restore, Atlas calls
   `DescribeKey` and `Encrypt` on key A as role B. Without `Encrypt`: `AccessDenied … not authorized to perform: kms:Encrypt`.

To see which one you have, open CloudTrail **in account B** and filter on event source `kms.amazonaws.com` and role B.

## Accounts without internet access

Tested from A to B on 2026-12-01, with both accounts limited to a VPC without internet or NAT gateway and interface
endpoints for KMS and STS.

```hcl
require_private_networking = true
```

Atlas then reaches KMS over AWS PrivateLink. It uses **its own** interface endpoints, one per Atlas project, in AWS
accounts owned by Atlas. Endpoints in your VPCs serve your own workloads; Atlas does not use them.

### Lock the keys to endpoints

With these variables set, a key denies `Encrypt`, `Decrypt`, `ReEncrypt*` and `GenerateDataKey*` unless the call comes
through a listed endpoint (`aws:SourceVpce`). Calls from the internet are denied too, for administrators as well.

```hcl
key_a_allowed_vpce_ids = [
  "vpce-<Atlas endpoint of project A>",
  "vpce-<Atlas endpoint of project B>", # required for A to B restores
  "vpce-<your KMS endpoint in account A>",
]
key_b_allowed_vpce_ids = [
  "vpce-<Atlas endpoint of project B>",
  "vpce-<your KMS endpoint in account B>",
]
```

Role B uses key A through **project B's** endpoint. Without it on key A, the restore fails with
`INVALID_SNAPSHOT_RESTORE_ENCRYPTION`. For restores from B to A, add project A's endpoint to key B (not tested with the lock).

Two applies are needed: apply with `require_private_networking`, read each Atlas endpoint ID from `vpcEndpointId` on a KMS
event in that account's CloudTrail, then set the lists. A list that misses an endpoint Atlas uses cuts Atlas off from
the key, so try it on a test project first.

### What stays public

Atlas's `AssumeRole` calls on role A and role B came over the internet to STS in `us-east-1`, from an AWS account owned
by Atlas. Requiring a VPC endpoint for them, in the trust policy or with an SCP or RCP, should therefore block Atlas
(not tested).

## Requirements

- Both keys in the same region (an Atlas rule).
- Target cluster M10 or larger, with encryption at rest from the same provider (AWS).
- Project Owner on the target project to run the restore.
- The source key must stay enabled for as long as you want to restore its snapshots.
- A payment method on the Atlas organization, otherwise cluster creation fails with HTTP 402.

## Usage

```sh
export MONGODB_ATLAS_CLIENT_ID=...
export MONGODB_ATLAS_CLIENT_SECRET=...
# AWS credentials able to assume deploy_role_name in both accounts.

cp terraform.tfvars.example terraform.tfvars
terraform init
terraform apply
```

### Run the restore

`terraform apply` does not restore anything. With a bearer token for the Atlas API in `$TOKEN`:

```sh
API=https://cloud.mongodb.com/api/atlas/v2
H="Accept: application/vnd.atlas.2024-08-05+json"

# 1. Snapshot cluster A. Wait until its status is "completed".
curl -X POST -H "Authorization: Bearer $TOKEN" -H "$H" -H "Content-Type: application/vnd.atlas.2024-08-05+json" \
  "$API/groups/$PROJECT_A/clusters/project-a/backup/snapshots" -d '{"description":"cross-project","retentionInDays":1}'

# 2. Restore it into cluster B. This replaces the data in cluster B.
curl -X POST -H "Authorization: Bearer $TOKEN" -H "$H" -H "Content-Type: application/vnd.atlas.2024-08-05+json" \
  "$API/groups/$PROJECT_A/clusters/project-a/backup/restoreJobs" \
  -d "{\"deliveryType\":\"automated\",\"snapshotId\":\"$SNAPSHOT\",\"targetClusterName\":\"project-b\",\"targetGroupId\":\"$PROJECT_B\"}"
```

The job is done when `finishedAt` is set and `failed` is `false`.

## Clean up

`terraform destroy` removes the clusters and schedules both keys for deletion. Snapshots taken with a deleted key can
no longer be restored.
