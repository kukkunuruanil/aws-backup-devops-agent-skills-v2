# Path: Backup role

Part of `aws-backup-failure-investigation`. The agent loads this file in Step 3 when the failure class is **Backup role**, or when an earlier path ruled itself out. Use the label **Backup role** for "Failure class" in the root cause.

Search for change events listed under **Backup role** in [cloudtrail-events-by-path.md](cloudtrail-events-by-path.md). The documented behavior for this path is under **Backup role** in [aws-backup-docs.md](aws-backup-docs.md).

If this path doesn't explain the failure, the next path is **Encryption key**.

## Investigation procedure

1. `iam:GetRole` on `iamRoleArn`: the trust policy must allow
   `backup.amazonaws.com`.
2. `iam:ListAttachedRolePolicies` and `iam:ListRolePolicies`: confirm the
   AWS Backup service role policies, or equivalent permissions for the
   resource type.
3. Confirm the role can use the keys involved (`kms:Decrypt`,
   `kms:GenerateDataKey`, `kms:CreateGrant`).
4. CloudTrail: `DetachRolePolicy`, `DeleteRolePolicy`, `PutRolePolicy`,
   `UpdateAssumeRolePolicy`, `DeleteRole`.
5. If a `DetachRolePolicy` event hides the policy name, compare the role's
   attached policies with `AWSBackupDefaultServiceRole` (if it exists) and name
   the missing policy as "inferred from the default service role". The
   documented default is `AWSBackupServiceRolePolicyForBackup` ([IAM service
   roles](https://docs.aws.amazon.com/aws-backup/latest/devguide/iam-service-roles.html)).
6. Tag-based selections: `ProcessBackupPlanSelection` with a `tag:GetResources`
   error, then service control policies (`organizations:ListPoliciesForTarget`).

## Read the results

- A role change before the first failure is the cause.
- A trust policy without `backup.amazonaws.com` means AWS Backup can't assume
  the role.
- An SCP that denies `tag:GetResources` breaks tag-based selections even when
  the role allows it.
- The role is unchanged and complete: go to the **Encryption key** path ([path-encryption-key.md](path-encryption-key.md)).
