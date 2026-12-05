---
name: aws-backup-incident-summary
description: >-
  Use this skill to write the investigation summary card, the Slack card, and
  its replies for an investigation of a failed AWS Backup backup job or copy
  job, started by a Backup Job State Change or Copy Job State Change event or by
  a status message such as "KMS key is disabled", "insufficient privileges", or
  "lifecycle is outside the valid range for backup vault". Sets the card
  sections, their order and labels, and when to reply, so backup administrators
  see the failed job, the data at risk, the cause, and the fix first. Do not use
  it for investigations that are not about AWS Backup jobs.
metadata:
  author: kukkunuruanil
  version: "1.0.0"
  summary: "Card layout and reply rules for AWS Backup failure investigations: failed job, data at risk, cause, fix."
  aws-devops-agent-skills.agent-types: "INCIDENT_UI"
  aws-devops-agent-skills.aws-services: "AWS Backup"
  aws-devops-agent-skills.technical-domains: "Storage, Operations"
---
<!-- last_verified: NOT YET TESTED. -->

# AWS Backup Incident Summary

Use this skill when you write the summary card and the replies for an
investigation of a failed AWS Backup job. It changes only how the result is
presented. The investigation itself follows `aws-backup-failure-investigation`.

## Card header

`AWS Backup <state>: <resource name or ID> in <account>/<Region>`

Example: `AWS Backup FAILED: orders-efs in 111122223333/us-east-1`

## Card sections

Show these sections in this order, with these labels. Leave a section out only
when the investigation has no data for it yet, and show "Pending" while it
runs.

1. **Failed job:** job ID, job type (backup or copy), state, the status message
   quoted, vault, and plan and rule.
2. **Data at risk:** the newest recovery point and its age, and the number of
   missed scheduled backups. If none exists, say "No recovery point for this
   resource".
3. **Cause:** the failure class (the path name, such as Encryption key, or
   Unclassified) and the one-sentence cause.
4. **Proof:** the CloudTrail event with principal and time, or the
   configuration value, and a link to the AWS Backup Developer Guide page
   that explains the behavior.
5. **Blast radius:** other jobs, vaults, or plans with the same cause, or "None
   found".
6. **Fix:** the Now fix as an operation and target, and the operator steps.
   Mark it "Proposal, not executed" until an operator approves it.

Don't add a severity of "low" because the resource looks like a test resource.
Use the severity from the investigation.

## Replies

Reply in the card thread only at these moments:
- The cause is confirmed: failure class, cause, and proof in two sentences.
- A mitigation plan is posted: the first stage's operation and target.
- An operator step is needed: the command to run.
- The investigation concludes: data at risk and the fix status.

Don't post progress updates between these moments.
