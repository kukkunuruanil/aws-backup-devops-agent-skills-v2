---
name: aws-backup-cost-optimization
description: >-
  Use this skill when a user asks to reduce, review, or explain AWS Backup
  storage cost, asks why the AWS Backup bill went up, or a scheduled review
  looks for backup spend to remove. Finds retention longer than the
  organization's standard, warm recovery points that qualify for cold storage,
  cross-Region or cross-account copies that no standard requires, recovery
  points in EXPIRED status that AWS Backup couldn't delete, recovery points
  whose source resource no longer exists, and empty vaults, using read-only
  AWS Backup and AWS Cost Explorer data. Do not use it for backup coverage or
  unprotected resources (use aws-backup-coverage-review), for failed jobs (use
  aws-backup-failure-investigation), or for restoring data.
metadata:
  author: kukkunuruanil
  version: "1.0.0"
  summary: "Find and rank AWS Backup spend that your retention and copy standards don't require, with evidence and the risk of acting."
  aws-devops-agent-skills.agent-types: "CHAT, PREVENTION"
  aws-devops-agent-skills.aws-services: "AWS Backup"
  aws-devops-agent-skills.technical-domains: "Cost Optimization, Storage"
---
<!-- last_verified: NOT YET TESTED against a live account. -->

# AWS Backup Cost Optimization

Use this skill to find AWS Backup storage that costs money and that your
standards don't require. It is read-only and returns a ranked report. A person
decides what to change.

The skill never recommends retention below the minimum in your standards, even
when it would save money. Under-protection is a coverage finding and belongs to
`aws-backup-coverage-review`.

## Prerequisites

- Read-only access to AWS Backup and AWS Cost Explorer in each account. The
  APIs are listed in [references/data-collection.md](references/data-collection.md).
- Optional: a `backup-standards` memory store with the maximum retention per
  tier and the required copies. Without it, Steps 2 and 4 report
  "Needs a standard" instead of a finding.

---

## Workflow

- [ ] Step 1: Read the standards and the cost baseline
- [ ] Step 2: Retention above the standard
- [ ] Step 3: Cold storage
- [ ] Step 4: Copies no standard requires
- [ ] Step 5: Expired, orphaned, and empty
- [ ] Step 6: Rank, check the draft, and present it

## Step 1: Read the Standards and the Cost Baseline

1. Read `backup-standards` if it is attached: tiers, how a resource's tier is
   set (for example a `backup-tier` tag), maximum retention per tier, and the
   required copy destinations.
2. Get AWS Backup cost for the past three full months by usage type with
   `ce:GetCostAndUsage` (filter `SERVICE` = AWS Backup, group by `USAGE_TYPE`
   and `LINKED_ACCOUNT`). Use these figures for the baseline. Don't use list
   prices from memory.

## Step 2: Retention Above the Standard

For each backup rule and copy action (`backup:GetBackupPlan`), compare
`DeleteAfterDays` with the tier maximum. For each rule above it, count the
recovery points older than the maximum
(`backup:ListRecoveryPointsByBackupVault`) and sum `BackupSizeInBytes`.

Leave out recovery points in a vault whose Vault Lock `MinRetentionDays`
requires the retention. They can't be removed early.

## Step 3: Cold Storage

For resource types that support cold storage, find rules that keep warm
recovery points for a long time with no `MoveToColdStorageAfterDays`. Propose
a transition only when the recovery point can stay at least 90 days in cold
storage, so `DeleteAfterDays` is at least the transition day plus 90. See
[references/cost-rules.md](references/cost-rules.md) for the resource type
exceptions.

## Step 4: Copies No Standard Requires

List copy actions in each plan. Compare each destination Region and account
with the required copies in the standards. A copy that no requirement names is
a candidate. Sum the bytes in the destination vault that came from that copy
action.

## Step 5: Expired, Orphaned, and Empty

1. Recovery points with `Status` EXPIRED: AWS Backup couldn't delete them,
   often because the backup role's permissions changed. They keep incurring
   charges. Report them with the role from the recovery point.
2. Recovery points whose source resource no longer exists: check each
   resource ARN from `backup:ListProtectedResources` against the live
   resource. These may be the only copy of the data, so they are for owner
   review, never for deletion.
3. Vaults with no recovery points and no plan that targets them.

## Step 6: Rank, Check the Draft, and Present It

Return a report with these sections:

1. **Summary:** the three-month AWS Backup cost by account and the total size
   of the candidates.
2. **Findings**, ranked by size of the candidate storage, each with: account,
   Region, vault or plan, the evidence, the standard it exceeds (or "Needs a
   standard"), the size, the change to consider, and the risk of acting.
3. **Owner review:** orphaned recovery points and EXPIRED recovery points.
4. **Gaps:** accounts, Regions, and APIs that couldn't be read.

Before you present it:
- Every size came from an API call in this session.
- No finding proposes retention below a standard minimum or inside a Vault
  Lock minimum.
- No recovery point is recommended for deletion. Deletes are manual operator
  steps after the owner confirms.
- Cost figures come from Cost Explorer, not from list prices.

## Critical Rules

- **Read-only.** Propose changes with the exact operation and target, such as
  `backup:UpdateBackupPlan` on the plan ID. They run only after an operator
  approves them.
- **Never below the minimum.** Under-retention is a coverage finding.
- **Deletes are manual.** The agent doesn't perform delete-class operations.
- **No invented prices.** Use Cost Explorer data, or report the size only.

## Gotchas

- A copy action without its own lifecycle uses the source lifecycle.
- `ListProtectedResources` keeps listing resources after they are deleted.
- Recovery points in a compliance-mode locked vault can't be deleted before
  `MinRetentionDays`.

## References

- [references/cost-rules.md](references/cost-rules.md): cold storage rules and exceptions
- [references/data-collection.md](references/data-collection.md): read-only APIs and IAM actions
