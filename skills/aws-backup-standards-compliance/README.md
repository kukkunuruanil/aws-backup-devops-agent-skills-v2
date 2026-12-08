# AWS Backup Standards Compliance

Checks AWS Backup plans, vaults, copy actions, Vault Lock settings, and keys against **your own tiered standards**, kept in a `backup-standards` memory store, and ranks the gaps by tier with evidence and the AWS Well-Architected best practice.

> **Sample code.** This skill is provided as sample code. It is not intended for production use without additional review and testing. Validate it in a non-production environment first, and review its IAM permissions against your organization's policies.

## Why it exists next to the community coverage review

The community `aws-backup-coverage-review` skill finds unprotected resources and rates posture with fixed defaults. This skill answers a different question: does the configuration meet the numbers *you* chose, per tier. A policy change is a memory edit, not a skill edit.

## Prerequisites

- The `backup-standards` memory store, attached to the agent that runs the skill. Example content is in `standards-memory/` at the repository root. Layout: `references/standards-schema.md`.
- Read-only permissions in `references/data-collection.md`, all in `AIDevOpsAgentAccessPolicy`.

## How to Use This Skill

Add it with the agent types On-demand and Evaluation (`CHAT`, `PREVENTION`), and attach it to the `aws-backup-weekly-review` custom agent, or ask in chat.

Sample prompts:
- "Do our tier-1 backups meet our backup standards?"
- "Which plans keep tier-1 data for less than the minimum?"

## Status

Version 1.0.1 behavior (Standards used block) was exercised against seeded gaps in one lab account. See `lab/TEST_PLAN.md`, tests T1 and T2.
