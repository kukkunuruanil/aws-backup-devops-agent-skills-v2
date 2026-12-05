# Path: Vault Lock retention

Part of `aws-backup-failure-investigation`. The agent loads this file in Step 3 when the failure class is **Vault Lock retention**, or when an earlier path ruled itself out. Use the label **Vault Lock retention** for "Failure class" in the root cause.

Search for change events listed under **Vault Lock retention** in [cloudtrail-events-by-path.md](cloudtrail-events-by-path.md). The documented behavior for this path is under **Vault Lock retention** in [aws-backup-docs.md](aws-backup-docs.md).

If this path doesn't explain the failure, report it as Unclassified.

## Investigation procedure

1. `backup:DescribeBackupVault` on the target vault: `Locked`,
   `MinRetentionDays`, `MaxRetentionDays`, `LockDate`.
2. The rule or copy action lifecycle from `backup:GetBackupPlan`. A copy action
   without its own lifecycle uses the source backup's lifecycle.
3. CloudTrail: `PutBackupVaultLockConfiguration`, `UpdateBackupPlan`.

## Read the results

- `DeleteAfterDays` below `MinRetentionDays`, above `MaxRetentionDays`, or
  unset while `MaxRetentionDays` is set: the job fails by design.
- A lock added after the plan is the change that broke it.
- In compliance mode after `LockDate`, the lock can't change. Fix the plan.
