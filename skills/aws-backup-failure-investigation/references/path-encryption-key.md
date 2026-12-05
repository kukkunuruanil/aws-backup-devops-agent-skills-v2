# Path: Encryption key

Part of `aws-backup-failure-investigation`. The agent loads this file in Step 3 when the failure class is **Encryption key**, or when an earlier path ruled itself out. Use the label **Encryption key** for "Failure class" in the root cause.

Search for change events listed under **Encryption key** in [cloudtrail-events-by-path.md](cloudtrail-events-by-path.md). The documented behavior for this path is under **Encryption key** in [aws-backup-docs.md](aws-backup-docs.md).

If this path doesn't explain the failure, the next path is **Copy destination** for a copy job. For a backup job, report it as Unclassified.

## Investigation procedure

1. Find the right key. For resource types that AWS Backup fully manages, such
   as Amazon EFS, it is the vault key (`EncryptionKeyArn` from
   `backup:DescribeBackupVault`). For other types, such as Amazon EBS and
   Amazon RDS, it is the source resource's own key.
2. `kms:DescribeKey` for `KeyState`, and `kms:GetKeyPolicy`. For a copy job,
   check the source key and the destination key.
3. CloudTrail: `DisableKey`, `ScheduleKeyDeletion`, `PutKeyPolicy`,
   `RevokeGrant`, `DeleteImportedKeyMaterial`.
4. RDS only: compare scheduled and on-demand results for the same instance.

## Read the results

- `KeyState` Disabled or PendingDeletion is the cause.
- A key policy that no longer allows the account or the backup role is the
  cause.
- Scheduled RDS backups fail while on-demand ones succeed: add the backup role
  to the key.
- The key is healthy and the policy is correct: go to the **Copy destination** path ([path-copy-destination.md](path-copy-destination.md)) for a copy job,
  otherwise report it as Unclassified (Step 4 in `SKILL.md`).
