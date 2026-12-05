# AWS Backup Cost Optimization

Finds AWS Backup storage that your standards don't require and ranks it: retention above the standard, cold storage candidates, copies no standard requires, EXPIRED recovery points, orphaned recovery points, and empty vaults. Uses AWS Cost Explorer for cost figures.

> **Sample code.** This skill is provided as sample code. It is not intended for production use without additional review and testing. Validate it in a non-production environment first, and review its IAM permissions against your organization's policies.

## Prerequisites

- Read-only permissions in `references/data-collection.md`, all in `AIDevOpsAgentAccessPolicy`.
- Optional: a `backup-standards` memory store with maximum retention per tier and required copies. Example memories are in `standards-memory/` at the repository root.

## How to Use This Skill

Add it with the agent types On-demand and Evaluation (`CHAT`, `PREVENTION`). Ask in chat, or attach it to the `aws-backup-weekly-review` custom agent.

Sample prompts:
- "Find AWS Backup storage I can stop paying for."
- "Why did my AWS Backup bill go up?"
