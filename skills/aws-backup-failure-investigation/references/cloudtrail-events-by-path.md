# CloudTrail events to check, by path

Look in the account and Region that own the failed job. Search from the previous successful job (or 7 days back) to the failure. A change is a suspect only if it precedes the first failure.

| Path | Service (eventSource) | Event names |
|---|---|---|
| Job couldn't start or finish | backup.amazonaws.com | `StopBackupJob`, `DeleteBackupVault`, `DeleteBackupPlan`, `UpdateBackupPlan`, `DeleteBackupSelection`, `StartBackupJob` (overlapping on-demand job) |
| Job couldn't start or finish | the resource's own service | delete or modify events on the resource (for example `DeleteVolume`, `DeleteTable`, `ModifyDBInstance`) |
| Backup role | iam.amazonaws.com | `DetachRolePolicy`, `DeleteRolePolicy`, `PutRolePolicy`, `AttachRolePolicy`, `UpdateAssumeRolePolicy`, `DeleteRole` |
| Backup role | backup.amazonaws.com | `ProcessBackupPlanSelection` (look for a `tag:GetResources` error) |
| Backup role | organizations.amazonaws.com | `AttachPolicy`, `DetachPolicy`, `UpdatePolicy` (SCP changes) |
| Encryption key | kms.amazonaws.com | `DisableKey`, `ScheduleKeyDeletion`, `PutKeyPolicy`, `RevokeGrant`, `DeleteImportedKeyMaterial` |
| Copy destination | backup.amazonaws.com | `PutBackupVaultAccessPolicy`, `DeleteBackupVaultAccessPolicy`, `UpdateBackupPlan` (copy action changed) |
| Copy destination | kms.amazonaws.com | `PutKeyPolicy` on the source key |
| Copy destination | organizations.amazonaws.com | `MoveAccount`, `RemoveAccountFromOrganization`, tag policy changes |
| Vault Lock retention | backup.amazonaws.com | `PutBackupVaultLockConfiguration`, `DeleteBackupVaultLockConfiguration`, `UpdateBackupPlan` |

## AWS Backup service events in CloudTrail
AWS Backup also writes its own events, including `BackupJobStarted`, `BackupJobCompleted`, `CopyJobStarted`, `CopyJobCompleted`, `RecoveryPointCreated` and `ProcessBackupPlanSelection`. They show when a job started and whether a plan selection ran. They are not made through the public APIs.

## Reading a result
- Compare the event time with the job's `creationDate`.
- Record the identity that made the change (`userIdentity`) so the report can name who and what changed.
- If CloudTrail shows no relevant event, say so. A configuration that was wrong from the start has no change event.
