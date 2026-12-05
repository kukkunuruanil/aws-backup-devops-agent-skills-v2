# AWS Backup Weekly Review (custom agent)

Runs the community `aws-backup-coverage-review` skill and `aws-backup-cost-optimization` on a schedule across every connected account, and reports one artifact, recommendations, and a short notification.

> **Sample code.** This skill is provided as sample code. It is not intended for production use without additional review and testing. Validate it in a non-production environment first, and review its IAM permissions against your organization's policies.

## Create it

1. In the AWS Ops Agent web app, create a custom agent named `aws-backup-weekly-review` and paste `SYSTEM_PROMPT.md`.
2. Tools: read-only AWS tools only.
3. Skills: `aws-backup-coverage-review` (add it from the Skills Catalog) and `aws-backup-cost-optimization`.
4. Memory stores: `backup-standards`, if you created it.
5. Trigger: a schedule, for example `rate(7 days)`. Choose **Run Now** for a first run.
