# AWS Backup Failure Investigation

Structured root cause analysis for failed AWS Backup backup and copy jobs. Every investigation returns the same nine-part root cause: failure class, cause, proof, documented behavior, timeline, blast radius, data protection exposure, fix, and what was ruled out.

> **Sample code.** This skill is provided as sample code. It is not intended for production use without additional review and testing. Validate it in a non-production environment first, and review its IAM permissions against your organization's policies.

## What It Does

- Classifies the failure from the job state and status message into one of five failure classes, each with its own investigation path: Job couldn't start or finish, Backup role, Encryption key, Copy destination, Vault Lock retention. Anything else is Unclassified.
- Follows the paths in a fixed check order and proves the cause with a CloudTrail change event or a configuration value.
- Builds a timeline (last successful job, change, first failure), the blast radius (other jobs, vaults, or plans with the same cause), and the exposure (newest recovery point, its age, missed scheduled backups).
- Proposes the fix as an exact operation and target, with rollback and CLI command, and marks the steps that stay with the operator (starting a job, deletes, IAM and key policy edits).
- Checks every statement about AWS Backup behavior against the [AWS Backup Developer Guide](https://docs.aws.amazon.com/aws-backup/latest/devguide/whatisbackup.html) and cites the page. Statements it can't confirm are removed or labeled as observed only, and documentation is never used as evidence about the account.
- Never decides that a change was a test or harmless. It reports who changed what and when, and proposes the fix.

## Prerequisites

- An Agent Space with the account that runs the backup jobs connected. For cross-account copies, connect the destination account too.
- Read-only permissions in `references/data-collection.md`. All of them are in the AWS managed `AIDevOpsAgentAccessPolicy`.
- Optional: an event pipeline that starts an investigation for each failed job, such as the one in [Automate root cause analysis for AWS Backup failures with AWS DevOps Agent](https://aws.amazon.com/blogs/storage/automate-root-cause-analysis-for-aws-backup-failures-with-aws-devops-agent/).

## How to Use This Skill

1. Add the skill to your Agent Space (Knowledge, Skills, Add skill). The agent types are Incident RCA and On-demand (`INCIDENT_RCA`, `CHAT`).
2. Optionally add `aws-backup-incident-summary` (Incident UI) to shape the investigation card.
3. Let a failed job start an investigation, or ask in chat.

Sample prompts:
- "Why did AWS Backup job 1a2b3c4d-... fail?"
- "Copy jobs from vault orders-vault to the archive account keep failing. Why?"

## Related skills

| Skill | Use it for |
|---|---|
| `aws-backup-coverage-review` | What isn't backed up, and backup posture |
| `aws-backup-cost-optimization` | Backup storage you can stop paying for |
| `aws-backup-incident-summary` | The card and replies for these investigations |

## How to Review This Skill

Start with **How This Skill Works** near the top of `SKILL.md`. It holds the routing table, the check order with the reason for each step, and links to each path file. You don't need to read anything else to understand what the skill does.

```mermaid
flowchart TD
    E[Failed backup or copy job] --> S[Step 1: Collect the signals]
    S --> C{Step 2: Classify by status message}
    C -->|EXPIRED, ABORTED, missing vault or resource| A[Job couldn't start or finish]
    C -->|not authorized, insufficient privileges| B[Backup role]
    C -->|KMS key disabled or access denied| K[Encryption key]
    C -->|copy job errors| D[Copy destination]
    C -->|lifecycle outside the valid range| V[Vault Lock retention]
    C -->|no match| U[Unclassified]
    A -. ruled out .-> B
    B -. ruled out .-> K
    K -. copy job, ruled out .-> D
    D -. ruled out .-> V
    A & B & K & D & V & U --> T[Step 4: Timeline, blast radius, exposure]
    T --> R[Step 5: Nine-part root cause]
    R --> G[Step 6: Validate against the AWS Backup Developer Guide]
    G --> Q[Step 7: Check the draft and present it]
```

| File | What it holds | Edit it when |
|---|---|---|
| `SKILL.md` | Routing table, check order, workflow, root cause format, validation step, rules | The flow, the root cause format, or a rule changes |
| `references/path-job-could-not-run.md` | Procedure and result rules for expired, aborted, overlapping jobs and missing vaults or resources | You learn a new start or finish failure pattern |
| `references/path-backup-role.md` | Backup role trust, permissions, SCPs | A role or SCP check changes |
| `references/path-encryption-key.md` | Which key to check, key state, key policy, RDS scheduled versus on-demand | A key check changes |
| `references/path-copy-destination.md` | Cross-account and cross-Region copy checks | A copy prerequisite changes |
| `references/path-vault-lock-retention.md` | Vault Lock range against plan lifecycle | A Vault Lock rule changes |
| `references/failure-signatures.md` | Status messages mapped to a path, each with its source | You see a new status message |
| `references/cloudtrail-events-by-path.md` | Change events to search for each path | A new change event matters |
| `references/aws-backup-docs.md` | AWS Backup Developer Guide pages and documented behavior, by path | The documentation changes |
| `references/backup-limits-and-thresholds.md` | Windows, quotas, Vault Lock and cold storage limits | A limit changes |
| `references/copy-prerequisites.md` | Example key policy and vault access policy for copies | The copy policy shape changes |
| `references/data-collection.md` | Read-only APIs per step and their IAM actions | You add or remove an API call |
| `evals/evals.json` | Test cases, positive and negative | You add a path or change the output |

**Keep the names in step.** The path names are used in four places: the routing table in `SKILL.md`, the path file title, the Path column in the reference tables, and the "Failure class" label in the root cause. When you rename or add a path, update all four and the evals in the same pull request.
