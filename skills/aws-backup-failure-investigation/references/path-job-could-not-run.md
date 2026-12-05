# Path: Job couldn't start or finish

Part of `aws-backup-failure-investigation`. The agent loads this file in Step 3 when the failure class is **Job couldn't start or finish**, or when an earlier path ruled itself out. Use the label **Job couldn't start or finish** for "Failure class" in the root cause.

Search for change events listed under **Job couldn't start or finish** in [cloudtrail-events-by-path.md](cloudtrail-events-by-path.md). The documented behavior for this path is under **Job couldn't start or finish** in [aws-backup-docs.md](aws-backup-docs.md).

If this path doesn't explain the failure, the next path is **Backup role**.

## Investigation procedure

1. ABORTED with "stopped by user": find `StopBackupJob`. Report who stopped it
   and when. This is not a fault. Go to Step 4 in `SKILL.md`, then Step 5.
2. EXPIRED: read `PercentDone`, `BytesTransferred`, and `StartBy`, and compare
   them with the rule's `CompletionWindowMinutes`. List jobs for the same
   resource in the same period (`backup:ListBackupJobs` by resource ARN).
3. Missing vault: `backup:DescribeBackupVault`, then `DeleteBackupVault` in
   CloudTrail.
4. Missing resource: describe it with its own service, then look for delete or
   modify events.
5. Check scheduling conflicts in
   [backup-limits-and-thresholds.md](backup-limits-and-thresholds.md).

## Read the results

- Another job overlapped: two rules or an on-demand job collided. Stagger them.
- `PercentDone` still rising when the window closed: lengthen the window.
- The vault or resource was deleted: the plan or selection points at something
  gone.
- None fits: go to the **Backup role** path ([path-backup-role.md](path-backup-role.md)).
