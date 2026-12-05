# Data collection

Every call is read-only and runs with the agent's built-in AWS tool in the account and Region that own the job. All IAM actions below are in the AWS managed `AIDevOpsAgentAccessPolicy` (`backup:Describe*`, `backup:List*`, `backup:GetBackupPlan`, `backup:GetBackupVaultAccessPolicy`, `kms:DescribeKey`, `kms:GetKeyPolicy`, `kms:ListGrants`, `iam:GetRole`, `iam:GetRolePolicy`, `iam:ListAttachedRolePolicies`, `iam:ListRolePolicies`, `cloudtrail:LookupEvents`, `health:Describe*`, `organizations:Describe*`, `organizations:List*`, `tag:GetResources`, and `Describe*` for the resource services).

## Calls by step

| Step | API | Used for |
|---|---|---|
| 1 Signals | `backup:DescribeBackupJob`, `backup:DescribeCopyJob` | Fields missing from the event payload |
| 3 Job couldn't start or finish | `backup:ListBackupJobs` (`ByResourceArn`, `ByCreatedAfter`) | Overlapping jobs |
| 3 Job couldn't start or finish | `backup:GetBackupPlan` | `CompletionWindowMinutes`, `StartWindowMinutes`, schedule |
| 3 Job couldn't start or finish, Vault Lock retention | `backup:DescribeBackupVault` | Vault existence, `EncryptionKeyArn`, `Locked`, `MinRetentionDays`, `MaxRetentionDays`, `LockDate` |
| 3 Backup role | `iam:GetRole`, `iam:ListAttachedRolePolicies`, `iam:ListRolePolicies`, `iam:GetRolePolicy` | Trust and permissions of the backup role |
| 3 Backup role | `organizations:ListPoliciesForTarget`, `organizations:DescribePolicy` | SCPs (works only where the agent can read AWS Organizations) |
| 3 Encryption key, Copy destination | `kms:DescribeKey`, `kms:GetKeyPolicy`, `kms:ListGrants` | Key state and who can use the key |
| 3 Copy destination | `backup:GetBackupVaultAccessPolicy` (destination account) | `backup:CopyIntoBackupVault` for the source account |
| 3 Copy destination | `organizations:DescribeAccount` | Both accounts in the same organization |
| 3 All paths | `cloudtrail:LookupEvents` | Change events, see `cloudtrail-events-by-path.md` |
| 4 | `backup:ListBackupJobs` (`ByResourceArn`, `ByState`) | Last successful job, other failures |
| 4 | `backup:ListRecoveryPointsByResource` (`ManagedByAWSBackupOnly=true`) | Newest recovery point and its age |
| 4 | `backup:ListBackupVaults`, `backup:ListBackupSelections` | Other vaults on the same key, other plans on the same role |
| 4 | `health:DescribeEvents` | Open AWS Health events for AWS Backup or the resource's service |

## Errors

| Error | What to do |
|---|---|
| `AccessDeniedException` | Record the API under Gaps and continue with the other checks |
| Throttling | Retry once with a smaller time range, then record under Gaps |
| Destination account not connected | Record every destination check in the Copy destination path as a Gap |
| CloudTrail returns nothing | Say so. A configuration that was wrong from the start has no change event. |
