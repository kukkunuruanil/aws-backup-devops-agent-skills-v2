# Lab: try the Part 2 skills in your own account

This folder lets you reproduce the tests behind the blog post *Building proactive AWS Backup reviews with AWS Ops Agent skills*. You deploy the skills and the weekly-review custom agent into an Agent Space, seed some deliberate backup problems, and see what the agent reports.

> **Use a non-production lab account.** The scripts create and delete AWS Backup plans, vaults, KMS keys, an IAM role, and an EFS file system, and they inject faults (disabled keys, detached policies) on purpose. Every script stops if the account ID does not match `LAB_ACCOUNT`.

## What is here

| Path | Purpose |
|---|---|
| [`TEST_PLAN.md`](TEST_PLAN.md) | The tests, T0 to T5, with expected results and tables to fill in. Start here. |
| [`lab.env.example`](lab.env.example) | Your account, Region, Agent Space, and asset IDs. |
| [`scripts/`](scripts/) | Deploy, seed, fault, run, and export scripts. All are zsh and macOS-friendly. |
| [`evidence/`](evidence/) | The author's run log and one Slack thread, with account and asset IDs replaced. Raw journals are not published. |

## Test map

| Test | Question | Needs |
|---|---|---|
| T0 | Do the skills and agent deploy? | Agent Space, CLI profile |
| T1 | Does the weekly review find seeded gaps (uncovered tier-1 file system, short retention, no copy, no Vault Lock, default key) and keep the cost finding separate? | T0, standards memory, seeded gaps |
| T2 | Does a change to the standards memory change the report with no skill edit? | T1 |
| T3 | Does feedback on a wrong root cause become a reflection that fixes the next investigation? | Failure skill, takes two days |
| T4 | Can the agent apply an approved fix with a role you control? | Elevated role (optional) |
| T5 | Does failure skill 1.0.1 fix the issues seen in 1.0.0? | Fault scripts |

## Prerequisites

- An AWS Ops Agent (formerly AWS DevOps Agent) Agent Space in a lab account, with the AWS CLI v2 `devops-agent` commands available, and a GitHub account connected if you import skills from GitHub.
- A CLI profile with permissions listed in `TEST_PLAN.md`.
- The Part 1 pipeline (EventBridge rule `BackupFailures-TriggerInvestigation` and bridge Lambda) if you run T3 to T5. Limit the rule to your lab account while testing, because the agent links nearby failures from other accounts into one investigation.
- zsh, python3, zip, and base64.

## Quick start

1. Clone this repository and check out the branch you want to test.
2. Configure the lab:
   ```
   cp lab/lab.env.example ~/.backup-lab.env
   # edit it: LAB_PROFILE, LAB_REGION, LAB_ACCOUNT, LAB_SPACE, LAB_REPO
   ```
3. Copy the scripts to `/tmp` (they call each other there) and build the lab resources:
   ```
   cp lab/scripts/* /tmp/
   zsh /tmp/lab2-setup.sh
   ```
4. Deploy the skills as Inactive, add the community `aws-backup-coverage-review` skill from **Knowledge, Skills, Browse catalog** in the web app, then copy each asset ID into `~/.backup-lab.env`:
   ```
   zsh /tmp/deploy-skills.sh
   zsh /tmp/create-standards-memory.sh
   ```
5. Follow [`TEST_PLAN.md`](TEST_PLAN.md) from T1.

## Cleanup

Run `zsh /tmp/seed-posture-gaps.sh cleanup`, deactivate the skills with `zsh /tmp/lab2-skill.sh deactivate`, remove the `account` filter edit from the EventBridge rule if you added one, and delete the lab resources (schedule KMS key deletion with the 7-day minimum). Recommendations the agent creates on the Improvements page cannot be deleted.

## Known limits

- The scripts were written against AWS CLI 2.35.11. That version has no `--preferences` option on `update-agent-space`, so turn on Agent Actions in the web app (see [`../directed-actions/README.md`](../directed-actions/README.md)).
- Custom agents need the `use_aws` tool assigned (the form has no tools field) and the review skills set to the **Generic** agent type. `lab2-create-review-agent.sh` and `lab2-fix-review-agent.sh` do both.
- Results from one run per cell are observations, not measurements. Repeat each cell before you rely on a range.
