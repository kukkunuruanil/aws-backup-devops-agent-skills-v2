---
name: aws-backup-standards-compliance
description: >-
  Use this skill when asked whether AWS Backup plans, vaults, and recovery
  points meet the organization's own backup standards, or during a scheduled
  backup review when a backup-standards memory store is attached. Checks tiered
  backup frequency and retention, required cross-Region and cross-account
  copies, Vault Lock mode and retention range, and customer managed key
  requirements against the standards in memory, and ranks the gaps by tier with
  evidence and the AWS Well-Architected best practice (REL09-BP01 to BP03). It
  needs the backup-standards store and stops if the store is empty. Do not use
  it to list unprotected resources or score general posture (use
  aws-backup-coverage-review), to find spend to remove (use
  aws-backup-cost-optimization), or to investigate failed jobs (use
  aws-backup-failure-investigation).
metadata:
  author: kukkunuruanil
  version: "1.0.1"
  summary: "Check AWS Backup plans, vaults, copies, Vault Lock, and keys against your own tiered standards in memory, and rank the gaps."
  aws-devops-agent-skills.agent-types: "GENERIC"
  aws-devops-agent-skills.aws-services: "AWS Backup, AWS IAM"
  aws-devops-agent-skills.technical-domains: "Governance, Storage"
---
<!-- last_verified: NOT YET TESTED. Run it against seeded gaps (lab/TEST_PLAN.md, test T1 and T2) before publishing. -->

# AWS Backup Standards Compliance

Use this skill to answer one question: **does our AWS Backup configuration meet
the standards we wrote down?** It reads your standards from the
`backup-standards` memory store and compares plans, vaults, copy actions, locks,
and keys with them. It is read-only.

It does not repeat the community `aws-backup-coverage-review` skill, which
finds unprotected resources and rates general posture with fixed defaults.
This skill is for your own tiers and numbers, so a policy change is a memory
edit and not a skill edit.

## When to Use This Skill

- A scheduled review (for example the `aws-backup-weekly-review` custom agent).
- A question such as "do our tier-1 backups meet our standard?" or "which plans
  keep tier-1 data for less than the minimum?"

Do not use it for failed jobs, unprotected-resource lists, or spend. The
boundary with the other skills is in the description.

## Prerequisites

- The `backup-standards` memory store, attached to the agent that runs this
  skill. Its layout is in [references/standards-schema.md](references/standards-schema.md).
- Read-only APIs in [references/data-collection.md](references/data-collection.md),
  all in the AWS managed `AIDevOpsAgentAccessPolicy`.

---

## Workflow

- [ ] Step 1: Load the standards
- [ ] Step 2: Scope accounts and Regions
- [ ] Step 3: Resolve each resource's tier
- [ ] Step 4: Check plans
- [ ] Step 5: Check vaults and keys
- [ ] Step 6: Check freshness
- [ ] Step 7: Rank and report

## Step 1: Load the Standards

Read every memory in `backup-standards`: tiers, coverage, retention, copies,
vault-lock, encryption. If the store is empty or unreadable, say so and stop.
Never invent a standard. If a domain has no memory, report that domain as
"Needs a standard" and skip it.

Write down the exact values you loaded, per tier (for example "tier-1:
daily, minimum 60 days, maximum 365 days"). Use only these values in every
later step, and print them as a **Standards used** block at the top of the
report. Other skills have their own fixed defaults, such as the coverage
review's 35-day retention check. Never use those as the standard. If you
mention one, label it "coverage review default".

## Step 2: Scope Accounts and Regions

For each connected account, list the Regions where AWS Backup is in use
(`backup:ListBackupVaults` per Region, and the Regions named in the copies
standard). Review each one. If you can't read an account or Region, record it
under Not reviewed with the error and continue.

## Step 3: Resolve Each Resource's Tier

Use the tag key from the tiers memory with `tag:GetResources`. A resource with
no tier tag is "untiered": list the count, and judge it by the default the
tiers memory gives. If `tag:GetResources` returns nothing, check whether a
service control policy denies it before you report resources as missing.

## Step 4: Check Plans

For each backup plan (`backup:ListBackupPlans`, `backup:GetBackupPlan`) and its
selections (`backup:ListBackupSelections`, `backup:GetBackupSelection`), find
the tiers of the resources it protects, then check each rule:

1. **Frequency** (the rule's schedule) against the tier's minimum frequency.
2. **Retention** (`DeleteAfterDays`, and `MoveToColdStorageAfterDays` plus 90
   days) against the tier's minimum. Below the minimum is a gap. Above the
   maximum is not a gap here: note it for `aws-backup-cost-optimization`.
3. **Copies** (`CopyActions`) against the required cross-Region and
   cross-account copies for the tier. A copy action without its own lifecycle
   follows the source rule's lifecycle.
4. **Vault** the rule writes to, for Step 5.

A tiered resource that no selection covers is a coverage finding. If
`aws-backup-coverage-review` ran in this task, use its result and don't
recompute it. If not, report the count once as "Tiered resources not in any
plan", and name that skill for the full list.

## Step 5: Check Vaults and Keys

For each vault that holds tiered data (`backup:DescribeBackupVault`):

1. **Vault Lock** (`Locked`, whether `LockDate` is set, `MinRetentionDays`,
   `MaxRetentionDays`) against the vault-lock memory. A lock without
   `LockDate` is governance mode. A plan retention outside the lock range is a
   gap, because its jobs fail.
2. **Key** (`EncryptionKeyArn`): customer managed or the AWS Backup managed
   key (`kms:DescribeKey`, `KeyManager`), key state, and rotation
   (`kms:GetKeyRotationStatus`) against the encryption memory.
3. **Copy destinations:** the destination vault's key must not be the AWS
   Backup managed key when a cross-account copy is required.

## Step 6: Check Freshness

For each tiered resource that a plan protects, compare the newest recovery
point (`backup:ListRecoveryPointsByResource` with `ManagedByAWSBackupOnly`
true) with the tier's frequency. A recovery point older than the frequency
plus one day is stale.

## Step 7: Rank and Report

Return, in this order:

1. **Standards used:** the values from Step 1, with each memory's name.
2. **Summary:** gaps by tier and by domain (frequency, retention, copies,
   Vault Lock, encryption, freshness), and the number of accounts and Regions
   reviewed and not reviewed.
3. **Ranked gaps.** Tier-1 first, then by risk. For each: tier, account and
   Region, resource or vault, the standard violated (the memory name and the
   value), the evidence (API result), the AWS Well-Architected best practice,
   and the first corrective step as an operation and target.
4. **Observations:** over-retention for the cost review, untiered resources,
   standards that are missing.
5. **Not reviewed:** accounts, Regions, and APIs that failed.

Well-Architected mapping, from
[REL 9: How do you back up data?](https://docs.aws.amazon.com/wellarchitected/latest/reliability-pillar/back-up-data.html):
frequency, retention, and freshness map to REL09-BP03; required copies map to
REL09-BP01; Vault Lock and keys map to REL09-BP02.

## Critical Rules

- **Read-only.** Propose each fix as an operation and target. A person decides.
- **Standards come from memory only.** Quote the memory name and the value for
  every gap, and check before you finish that each value matches the
  Standards used block. A mismatch is an error in the report.
- **Evidence only.** Every finding cites an API result from this run.
- **Deletes are manual.** Never recommend removing a compliance-mode Vault
  Lock.

## Gotchas

- `ListProtectedResources` keeps listing deleted resources.
- A governance-mode lock has no `LockDate`. A compliance-mode lock does, and
  can't change after that date.
- Cold storage needs retention of at least the transition day plus 90 days.

## References

- [references/standards-schema.md](references/standards-schema.md): the layout of the `backup-standards` memories
- [references/data-collection.md](references/data-collection.md): read-only APIs and errors
