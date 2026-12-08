# AWS Backup skills for AWS Ops Agent

Skills, a custom agent, and example memories that let [AWS Ops Agent](https://aws.amazon.com/ops-agent/) (formerly AWS DevOps Agent) investigate failed [AWS Backup](https://aws.amazon.com/backup/) jobs with a structured root cause, and review AWS Backup cost and coverage on a schedule.

> **Sample code.** Everything in this repository is sample code. It is not intended for production use without additional review and testing. Validate it in a non-production environment first, and review its IAM permissions against your organization's policies.

This repository accompanies the AWS Backup and AWS Ops Agent blog series. Part 1, [Automate root cause analysis for AWS Backup failures with AWS DevOps Agent](https://aws.amazon.com/blogs/storage/automate-root-cause-analysis-for-aws-backup-failures-with-aws-devops-agent/), builds the event pipeline that starts an investigation for each failed job.

The layout follows [aws/tools-for-devops-agent](https://github.com/aws/tools-for-devops-agent).

## How it works

```mermaid
flowchart LR
  F["Backup job fails"] --> P["Part 1 pipeline<br/>EventBridge, bridge Lambda, webhook"] --> I["Investigation"]
  SK["Skills from this repo<br/>failure investigation, incident summary"] --> I
  I --> R["Structured root cause<br/>cause, proof, blast radius, fix"]
  R -. "feedback" .-> RF[("reflections")] -.-> I
  R -. "approve" .-> FX["Directed action<br/>scoped fix"]
  W["Weekly review agent"] --> C["Coverage review"] & S["Standards compliance"] & O["Cost optimization"]
  M[("backup-standards memory")] --> S & O
  C & S & O --> A["One report: ranked gaps and costs"]
```

Two workflows share one Agent Space. The **reactive** one turns each failed job into a nine-line root cause that is checked against the AWS Backup Developer Guide. The **proactive** one runs a scheduled review of every connected account against standards you keep in memory, so a policy change is a memory edit and not a skill edit. Sequence diagrams, the five investigation paths, permission boundaries, and a component table are in [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

## Contents

| Path | What it is | Agent types |
|---|---|---|
| [`skills/aws-backup-failure-investigation/`](skills/aws-backup-failure-investigation/) | Structured root cause for failed backup and copy jobs: five named investigation paths, a nine-part root cause, and validation against the AWS Backup Developer Guide | Incident RCA, On-demand (`INCIDENT_RCA`, `CHAT`) |
| [`skills/aws-backup-incident-summary/`](skills/aws-backup-incident-summary/) | Card and Slack reply layout for those investigations: failed job, data at risk, cause, proof, blast radius, fix | Incident UI (`INCIDENT_UI`) |
| [`skills/aws-backup-cost-optimization/`](skills/aws-backup-cost-optimization/) | Backup storage your standards don't require, ranked, with Cost Explorer figures | On-demand, Evaluation (`CHAT`, `PREVENTION`) |
| [`skills/aws-backup-standards-compliance/`](skills/aws-backup-standards-compliance/) | Checks plans, vaults, copies, Vault Lock, and keys against the numbers in your `backup-standards` memory store | Custom agent (Generic) |
| [`custom-agents/aws-backup-weekly-review/`](custom-agents/aws-backup-weekly-review/) | Scheduled review that runs the community `aws-backup-coverage-review` skill, the standards compliance skill, and the cost skill | Custom agent |
| [`standards-memory/`](standards-memory/) | Example memories for a `backup-standards` memory store | Custom memory store |
| [`directed-actions/elevated-role.yaml`](directed-actions/elevated-role.yaml) | Optional elevated role for approved fixes | One role per account |
| [`lab/`](lab/) | **Try it yourself.** Setup, fault-injection and test scripts, and a test plan (T0 to T5) for a lab account | |
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | Workflow diagrams, components, and trust boundaries | |
| [`docs/TROUBLESHOOTING.md`](docs/TROUBLESHOOTING.md) | Symptoms and fixes seen in the lab | |
| [`docs/`](docs/) | Alignment review, fault-injection test plan, updated bridge Lambda for Part 1 | |

Backup coverage and posture come from the community [`aws-backup-coverage-review`](https://github.com/aws/tools-for-devops-agent/tree/main/skills/aws-backup-coverage-review) skill. Add it from the Skills Catalog. This repository doesn't duplicate it.

## Install

1. Connect a GitHub account to your Agent Space.
2. In the AWS Ops Agent web app, open **Knowledge**, choose **Skills**, choose **Add skill**, and choose **Import from repository**.
3. Enter a skill directory URL, for example `https://github.com/kukkunuruanil/aws-backup-devops-agent-skills-v2/tree/main/skills/aws-backup-failure-investigation`, and choose the agent types in the table.
4. After a change in this repository, choose **Sync** on the skill.

## Skill inventory

| Skill | Covers | Doesn't cover |
|---|---|---|
| `aws-backup-failure-investigation` | Backup and copy jobs in FAILED, ABORTED, EXPIRED | Restore jobs, coverage, cost |
| `aws-backup-incident-summary` | How those investigations are presented | The investigation itself |
| `aws-backup-standards-compliance` | Plans, vaults, copies, Vault Lock, and keys against your standards | Coverage (community skill), cost, failed jobs |
| `aws-backup-cost-optimization` | Retention above standard, cold storage, unrequired copies, EXPIRED and orphaned recovery points, empty vaults | Under-protection (coverage review), failed jobs |
| `aws-backup-coverage-review` (community) | Coverage, plan quality, vault posture, restore testing | Failed jobs, cost |

## What you create

| Where | What | How |
|---|---|---|
| Agent Space | Four skills from this repo (the failure and incident-summary skills Active, others Generic) plus the community `aws-backup-coverage-review` skill | Import from GitHub (see Install) and the Skills Catalog |
| Agent Space | `backup-standards` memory store with six memories | `lab/scripts/create-standards-memory.sh` or the console |
| Agent Space | Custom agent `aws-backup-weekly-review` with tools, skills, and the store | Console form plus `use_aws` assignment (see its README) |
| Member account (optional) | Elevated role for approved fixes | `directed-actions/elevated-role.yaml` |

## Clean up

Deactivate or delete the skills, the custom agent, and the memory store from the Agent Space. In a lab, `lab/README.md` lists the resources the test scripts create and how to remove them. Recommendations the agent creates can't be deleted.

## Try it in a lab

Open [`lab/README.md`](lab/README.md). It walks through configuring a lab account, deploying the skills and the weekly-review agent, seeding backup gaps and faults, and recording what the agent does. Use a non-production account.

## Status

Sample code. Failure skill 1.0.1 and standards compliance 1.0.0 were exercised in one lab account; the results in `lab/` are single-run observations, and yours will differ. Evals are in each skill's `evals/evals.json`. See [`docs/ALIGNMENT_REVIEW.md`](docs/ALIGNMENT_REVIEW.md).
