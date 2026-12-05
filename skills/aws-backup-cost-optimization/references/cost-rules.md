# Cost rules

## Cold storage
- Recovery points in cold storage must stay there at least 90 days, so `DeleteAfterDays` must be at least `MoveToColdStorageAfterDays` plus 90. The transition setting can't change after a recovery point moves to cold storage. Source: AWS Backup API reference, `Lifecycle`.
- Cold storage is available for backups of Amazon EBS, Amazon EFS, Amazon DynamoDB (with advanced features), Amazon Timestream, VMware virtual machines, and some on-premises and self-managed workloads. AWS Backup ignores the transition setting for other resource types. Source: AWS Backup FAQs and the "Feature availability by resource" table in the AWS Backup Developer Guide.
- Amazon EBS: the transition is available only for backups taken monthly or less often, with retention over 90 days. Archiving turns an incremental snapshot into a full snapshot, and restores from the archive tier take longer (up to 72 hours). A transition can raise cost for small, frequently changing volumes. Source: AWS News Blog, "Amazon EBS Snapshots Archive is now available with AWS Backup".

## Retention
- Retention above the tier maximum in `backup-standards` is a cost finding. Retention below the minimum is a coverage finding for `aws-backup-coverage-review`.
- A Vault Lock `MinRetentionDays` overrides the standard for recovery points already in the vault.

## Expired recovery points
- `Status` EXPIRED means AWS Backup couldn't delete the recovery point at the end of its retention, often because the backup role lost permissions. It keeps incurring storage charges until it is deleted.

## Pricing
- Use AWS Cost Explorer data for the account. Don't quote list prices from memory. If Cost Explorer isn't readable, report sizes only and say so under Gaps.
