# AWS Backup Weekly Review (custom agent)

Runs three skills on a schedule across every connected account and reports one artifact, recommendations, and a short notification: the community `aws-backup-coverage-review`, `aws-backup-standards-compliance`, and `aws-backup-cost-optimization`.

> **Sample code.** This is sample code. It is not intended for production use without additional review and testing. Validate it in a non-production environment first, and review its IAM permissions against your organization's policies.

## Create it

1. In the AWS Ops Agent web app, open **Agents**, then **Custom Agents**, choose **Create agent**, and choose **Form**.
2. **Name:** `aws-backup-weekly-review`. **System prompt:** paste `SYSTEM_PROMPT.md`, or import it from this repository (the form can import a system prompt from a Markdown file in GitHub).
3. **Skills:** `aws-backup-coverage-review`, `aws-backup-standards-compliance`, and `aws-backup-cost-optimization`. The skills must be Active to load.
4. **Memory stores:** `backup-standards`. The agent reads the stores you attach **and can write to attached custom stores**, so the prompt forbids it from changing the standards.
5. **Tools: add `use_aws`, `lookup_cloudtrail_events`, and `verify_aws_claim`.** The form has no tools field, so assign them in Chat or with `test-plan/scripts/lab/lab2-fix-review-agent.sh`. In the first lab run (T1-1) the agent had no tools and could not call any AWS API.
6. **Set the three review skills to the Generic agent type.** In T1-1, with On-demand and Evaluation, the custom agent mounted none of them. With Generic (T1-2) it mounted and followed all three.
7. Trigger: a schedule, for example `rate(7 days)`. Choose **Run Now** for a first run.

## Status

Version 1.1.0. Run in one lab account; see `lab/TEST_PLAN.md`, tests T1 and T2.
