# Path: Copy destination

Part of `aws-backup-failure-investigation`. The agent loads this file in Step 3 when the failure class is **Copy destination**, or when an earlier path ruled itself out. Use the label **Copy destination** for "Failure class" in the root cause.

Search for change events listed under **Copy destination** in [cloudtrail-events-by-path.md](cloudtrail-events-by-path.md). The documented behavior for this path is under **Copy destination** in [aws-backup-docs.md](aws-backup-docs.md).

If this path doesn't explain the failure, the next path is **Vault Lock retention**.

## Investigation procedure

Load [copy-prerequisites.md](copy-prerequisites.md).

1. Source and destination accounts are in the same organization.
2. The resource type supports the copy combination. RDS, Aurora, DocumentDB,
   and Neptune can't copy cross-account and cross-Region in one action.
3. The destination vault uses a customer managed key, not the AWS Backup
   managed key.
4. The source key policy allows the destination account.
5. `backup:CopyIntoBackupVault` is allowed in both places: the destination
   vault access policy for the source account
   (`backup:GetBackupVaultAccessPolicy` in the destination account), and the
   copy job's IAM role policy.
6. For tag errors, the organization's tag policy.

## Read the results
 each check that fails is the cause, in the order listed. If
all pass, go to the **Vault Lock retention** path ([path-vault-lock-retention.md](path-vault-lock-retention.md)).
