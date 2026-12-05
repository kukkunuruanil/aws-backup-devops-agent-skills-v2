# AWS Backup Developer Guide: pages to validate a root cause

Use this file in Step 6 to check that every statement about how AWS Backup behaves matches the [AWS Backup Developer Guide](https://docs.aws.amazon.com/aws-backup/latest/devguide/whatisbackup.html). Each row gives the page and the documented behavior, paraphrased, as it read on 2026-12-03. If you can open AWS documentation during the task, open the page and confirm the behavior there, because documentation changes. If you can't, use this file, and say the check used the skill's reference.

Documentation tells you how the service behaves. It is never evidence about this account. Proof for the root cause comes only from API results and CloudTrail events in this session.

## All failure classes

| Topic | Documented behavior | Page |
|---|---|---|
| Service overview | AWS Backup centralizes and automates data protection across AWS services, in the cloud and on premises. | [What is AWS Backup?](https://docs.aws.amazon.com/aws-backup/latest/devguide/whatisbackup.html) |
| Event shape | Backup Job State Change events carry the account in the top-level `account` field, and `detail` carries `state` and `statusMessage`. The documented example is a FAILED job whose vault "does not exist". | [Monitoring AWS Backup events using Amazon EventBridge](https://docs.aws.amazon.com/aws-backup/latest/devguide/eventbridge.html) |
| CloudTrail | AWS Backup API calls are logged in CloudTrail. | [Logging AWS Backup API calls with CloudTrail](https://docs.aws.amazon.com/aws-backup/latest/devguide/logging-using-cloudtrail.html) |
| Resource support | Which features (cross-Region copy, cross-account copy, cold storage, full AWS Backup management) each resource type supports. | [AWS Backup feature availability](https://docs.aws.amazon.com/aws-backup/latest/devguide/backup-feature-availability.html) |
| Quotas | Account and Region quotas for AWS Backup. | [AWS Backup quotas](https://docs.aws.amazon.com/aws-backup/latest/devguide/aws-backup-limits.html) |

## By path (failure class)

| Path | Documented behavior | Page |
|---|---|---|
| Job couldn't start or finish | AWS database services can't start backups 1 hour before or during their maintenance window or automatic backup window. Amazon FSx can't start backups 3 hours before or during those windows. | [Troubleshooting AWS Backup](https://docs.aws.amazon.com/aws-backup/latest/devguide/troubleshooting.html) |
| Job couldn't start or finish | A backup rule's "Start within" (default 8 hours) and "Complete within" (default 7 days) settings limit how long a job can wait to start and to finish. "Complete within" doesn't apply to Amazon FSx. | [Backup plan options and configuration](https://docs.aws.amazon.com/aws-backup/latest/devguide/plan-options-and-configuration.html), [Create a backup plan](https://docs.aws.amazon.com/aws-backup/latest/devguide/creating-a-backup-plan.html) |
| Backup role | The default service role is `AWSBackupDefaultServiceRole`, with the managed policies `AWSBackupServiceRolePolicyForBackup` and `AWSBackupServiceRolePolicyForRestores`. | [IAM service roles](https://docs.aws.amazon.com/aws-backup/latest/devguide/iam-service-roles.html) |
| Backup role | The service-linked role is a different role, used by AWS Backup itself. | [Using service-linked roles for AWS Backup](https://docs.aws.amazon.com/aws-backup/latest/devguide/using-service-linked-roles.html) |
| Backup role | Contents of the AWS managed policies. | [Managed policies for AWS Backup](https://docs.aws.amazon.com/aws-backup/latest/devguide/security-iam-awsmanpol.html) |
| Encryption key | Resource types that support full AWS Backup management are encrypted with the vault's KMS key. Other resource types typically inherit the encryption settings of the source resource. The IAM role must have access to the KMS key used to back up and restore. | [Encryption for backups in AWS Backup](https://docs.aws.amazon.com/aws-backup/latest/devguide/encryption.html) |
| Copy destination | Cross-account copy needs both accounts in the same organization in AWS Organizations. | [Creating backup copies across AWS accounts](https://docs.aws.amazon.com/aws-backup/latest/devguide/create-cross-account-backup.html) |
| Copy destination | `backup:CopyIntoBackupVault` must be in both the identity-based policy of the role and the resource-based policy of the destination vault. `AWSBackupServiceRolePolicyForBackup` includes it. | [Creating backup copies across AWS accounts](https://docs.aws.amazon.com/aws-backup/latest/devguide/create-cross-account-backup.html) |
| Copy destination | Vault access policies control who can copy into or act on a vault. | [Vault access policies](https://docs.aws.amazon.com/aws-backup/latest/devguide/create-a-vault-access-policy.html) |
| Copy destination | Cross-Region copy behavior and supported resource types. | [Creating backup copies across AWS Regions](https://docs.aws.amazon.com/aws-backup/latest/devguide/cross-region-backup.html), [Backup and tag copy](https://docs.aws.amazon.com/aws-backup/latest/devguide/recov-point-create-a-copy.html) |
| Vault Lock retention | New backup and copy jobs in a locked vault fail if their retention doesn't conform to the vault's minimum and maximum retention. Recovery points already in the vault aren't affected. Governance-mode locks can be removed by users with sufficient permissions. Compliance-mode locks can't be removed after the grace time. | [AWS Backup Vault Lock](https://docs.aws.amazon.com/aws-backup/latest/devguide/vault-lock.html) |
| Vault Lock retention | Recovery points in cold storage must stay there at least 90 days, so retention must be at least 90 days more than the transition setting. | [Lifecycle (API reference)](https://docs.aws.amazon.com/aws-backup/latest/devguide/API_Lifecycle.html) |

## API fields cited in a root cause

| Field | Page |
|---|---|
| `Locked`, `MinRetentionDays`, `MaxRetentionDays`, `LockDate`, `EncryptionKeyArn` | [DescribeBackupVault](https://docs.aws.amazon.com/aws-backup/latest/devguide/API_DescribeBackupVault.html) |
| `StatusMessage`, `PercentDone`, `BytesTransferred`, `StartBy` | [DescribeBackupJob](https://docs.aws.amazon.com/aws-backup/latest/devguide/API_DescribeBackupJob.html) |
| Copy job fields | [DescribeCopyJob](https://docs.aws.amazon.com/aws-backup/latest/devguide/API_DescribeCopyJob.html) |
| `ManagedByAWSBackupOnly` | [ListRecoveryPointsByResource](https://docs.aws.amazon.com/aws-backup/latest/devguide/API_ListRecoveryPointsByResource.html) |
