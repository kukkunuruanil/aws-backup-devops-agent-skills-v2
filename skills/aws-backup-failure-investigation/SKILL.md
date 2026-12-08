---
name: aws-backup-failure-investigation
description: >-
  Use this skill when an AWS Backup backup job or copy job is in FAILED,
  ABORTED, or EXPIRED state, when a Backup Job State Change or Copy Job State
  Change event starts an investigation, or when someone asks why an AWS Backup
  job failed. Covers jobs that expire or overlap, a missing vault or resource, backup role errors such as "not authorized
  to perform this operation" or "insufficient privileges", AWS KMS errors such
  as "KMS key is disabled" or "KMS key access denied", cross-account and
  cross-Region copy errors such as "same organization", "default Backup service
  managed key", or "Access Denied trying to call AWS Backup service", and Vault
  Lock errors such as "lifecycle is outside the valid range for backup vault".
  Produces a structured root cause with a failure class, a change timeline, the
  blast radius, and the data protection exposure, checked against the AWS
  Backup Developer Guide. Do not use it for restore job
  failures, backup coverage or posture reviews, or backup cost questions.
metadata:
  author: kukkunuruanil
  version: "1.0.1"
  summary: "Structured root cause analysis for failed AWS Backup backup and copy jobs, with failure class, change timeline, blast radius and recovery point exposure."
  aws-devops-agent-skills.agent-types: "INCIDENT_RCA, CHAT"
  aws-devops-agent-skills.aws-services: "AWS Backup, AWS IAM, AWS CloudTrail, Amazon EBS"
  aws-devops-agent-skills.technical-domains: "Storage, Operations, Security"
---
<!-- last_verified: 2026-12-08. Version 1.0.0 ran in 4 skill-active and 5 baseline lab runs on Amazon EFS (see evidence/run-log.md). The 1.0.1 changes are NOT yet tested: rerun every fault before publishing. -->

# AWS Backup Failure Investigation

Use this skill to find why an AWS Backup backup job or copy job failed and to
return the same structured root cause every time. The skill is read-only. It
classifies the failure, follows one investigation path, proves the cause with a CloudTrail
event or a configuration value, measures what the failure leaves unprotected,
checks every statement about AWS Backup behavior against the
[AWS Backup Developer Guide](https://docs.aws.amazon.com/aws-backup/latest/devguide/whatisbackup.html),
and proposes the fix.

A failed backup job can't be retried. The next scheduled run creates a new job,
and an on-demand job needs a new request. A fix therefore means removing the
cause so the next job succeeds, and closing the gap in recovery points until it
does.

## How This Skill Works

The agent classifies the failure from the job's status message, then follows
one investigation path. Each path is a separate file in `references/`.

| Status message or state | Failure class and path | Path file |
|---|---|---|
| ABORTED with "Backup job was stopped by user." (a person or a script stopped the job) | Job couldn't start or finish | [path-job-could-not-run.md](references/path-job-could-not-run.md) |
| EXPIRED, overlapping job, completion window, vault or resource "does not exist" | Job couldn't start or finish | [path-job-could-not-run.md](references/path-job-could-not-run.md) |
| "not authorized to perform this operation", "is not authorized to perform: <action>" naming the backup role, "insufficient privileges", tag permission errors | Backup role | [path-backup-role.md](references/path-backup-role.md) |
| "KMS key is disabled", "KMS key access denied", "KMS validation error", "Given key ID is not accessible" | Encryption key | [path-encryption-key.md](references/path-encryption-key.md) |
| Copy job: "same organization", "default Backup service managed key", "Access Denied trying to call AWS Backup service", tag policy | Copy destination | [path-copy-destination.md](references/path-copy-destination.md) |
| "lifecycle is outside the valid range for backup vault" | Vault Lock retention | [path-vault-lock-retention.md](references/path-vault-lock-retention.md) |
| None of these | Unclassified | No path. Report candidates and escalate. |

**Check order when more than one signal appears**, and why:

1. **Job couldn't start or finish:** the cheapest check, and it can end the
   investigation, for example when a person stopped the job.
2. **Backup role:** the role is the principal that calls AWS KMS, so a role
   problem can look like a key problem.
3. **Encryption key:** key state and key policy.
4. **Copy destination:** only for copy jobs.
5. **Vault Lock retention:** a distinctive message that rarely appears with
   the others.

Each path ends by naming the next path to try if it doesn't explain the
failure. The failure class label in the root cause is the path name.

**Use exactly one of these six class labels, spelled as shown, and never a
paraphrase:** `Job couldn't start or finish`, `Backup role`, `Encryption key`,
`Copy destination`, `Vault Lock retention`, `Unclassified`. A job that a
person or script stopped is `Job couldn't start or finish`, never
`Unclassified`.

## When to Use This Skill

- An investigation starts from a Backup Job State Change or Copy Job State
  Change event with state FAILED, ABORTED, or EXPIRED.
- A user asks in chat why a backup or copy job failed, or why a vault or plan
  keeps failing.

Do not use it for restore jobs, for "what isn't backed up" or other coverage
questions (use `aws-backup-coverage-review`), or for backup cost (use
`aws-backup-cost-optimization`).

## Prerequisites

- Read-only access in the account and Region that own the job. Every API in
  [references/data-collection.md](references/data-collection.md) is covered by
  the AWS managed `AIDevOpsAgentAccessPolicy`.
- For a cross-account copy, the destination account must also be connected to
  the Agent Space. If it isn't, record the destination checks as Gaps.
- Changes run only as directed actions that an operator approves.

---

## Workflow

Copy this checklist and tick each step as you finish it:

- [ ] Step 1: Collect the signals
- [ ] Step 2: Classify the failure
- [ ] Step 3: Follow the path
- [ ] Step 4: Build the timeline, blast radius, and exposure
- [ ] Step 5: Draft the root cause in the fixed format
- [ ] Step 6: Validate against the AWS Backup Developer Guide
- [ ] Step 7: Check the draft, fix it, then present it

## Step 1: Collect the Signals

From the incident payload, read: `state`, `statusMessage`, `resourceArn`,
`resourceType`, `iamRoleArn`, `backupVaultArn` (backup job),
`sourceBackupVaultArn` and `destinationBackupVaultArn` (copy job),
`createdBy` (plan, rule, and selection), the Region, and the account that owns
the job. In an EventBridge event the account is the top-level `account` field,
not a field in `detail`.

If a field is missing, call `backup:DescribeBackupJob` or
`backup:DescribeCopyJob` with the job ID. Investigate in the account and Region
that own the job, not in the account that hosts the Agent Space.

Record the symptom now, with its impact: job ID, state, the full status
message, resource, vault, plan and rule, account, Region, and the job's
creation time.

## Step 2: Classify the Failure

Match the job's state and full status message against the table in
**How This Skill Works**. The complete list of known messages, each with its
path and source, is in
[references/failure-signatures.md](references/failure-signatures.md).

If more than one signal appears, use the check order in **How This Skill
Works**. If none matches, the failure class is Unclassified: skip to Step 4.

## Step 3: Follow the Path

1. Load the path file for the failure class, and follow its investigation
   procedure and its "Read the results" rules.
2. Load [references/cloudtrail-events-by-path.md](references/cloudtrail-events-by-path.md).
   Search CloudTrail in the owning account and Region from the last successful
   job for the same resource, or 7 days back, to the failure. A change is a
   suspect only if it happened before the first failure.
3. If the path rules itself out, load the next path that it names. Record each
   path you leave under Ruled out, with the check that cleared it.

## Step 4: Build the Timeline, Blast Radius, and Exposure

Do this for every path, including Unclassified.

1. **Timeline.** The last successful job for the resource
   (`backup:ListBackupJobs` with `ByResourceArn` and `ByState` COMPLETED), the
   change event from Step 3 with its principal and time, and the first failed
   job.
2. **Blast radius.** Other jobs that failed with the same status message in the
   same account and Region in the past 24 hours (`backup:ListBackupJobs` with
   `ByState` FAILED). For a key cause, the other vaults that use the same key.
   For a role cause, the other plans whose selections use the same role.
3. **Data protection exposure.** The newest recovery point for the resource
   (`backup:ListRecoveryPointsByResource` with `ManagedByAWSBackupOnly` set to
   true), its age, and the rule's schedule. State how many scheduled backups
   have been missed. If no recovery point exists, say the resource has none.
4. **AWS-side signal.** `health:DescribeEvents` for AWS Backup and the
   resource's service in the Region around the failure. Name an AWS-side cause
   only with an open AWS Health event.

## Step 5: Draft the Root Cause in the Fixed Format

In an investigation, only the recorded symptom, findings, observations, and
gaps reach the investigation summary. Put the conclusion and the fix in the
root cause finding, not in a chat message. Record each piece of evidence as an
observation and link it to the finding it supports.

Write the root cause finding description as nine lines in this order. Start
each line with its label exactly as written, followed by a colon, and don't
merge lines or rename labels: `Failure class:`, `Cause:`, `Proof:`,
`Documented behavior:`, `Timeline:`, `Blast radius:`, `Exposure:`, `Fix:`,
`Ruled out:`.

1. **Failure class:** the path name: `Job couldn't start or finish`,
   `Backup role`, `Encryption key`, `Copy destination`,
   `Vault Lock retention`, or `Unclassified`.
2. **Cause:** one sentence: what is wrong, on which resource, and since when.
3. **Proof:** the CloudTrail event (event name, principal, time, request
   parameters) or the configuration value (for example `KeyState: Disabled`,
   `MinRetentionDays: 30` against `DeleteAfterDays: 7`).
4. **Documented behavior:** one sentence on why that value causes this
   failure, ending with the AWS Backup Developer Guide page title and URL
   from Step 6, for example "(Vault Lock,
   https://docs.aws.amazon.com/aws-backup/latest/devguide/vault-lock.html)".
   This line is required. If no page confirms the behavior, write
   "Observed in this account, not confirmed in documentation".
5. **Timeline:** last successful job, change, first failure, with times in UTC.
6. **Blast radius:** other affected jobs, vaults, or plans, or "None found"
   with what was checked.
7. **Exposure:** newest recovery point and its age, and the number of missed
   scheduled backups.
8. **Fix (proposal, not executed):**
   - **Now:** the change that lets the next job succeed, as the exact operation
     and target (for example `kms:EnableKey` on the key ARN), its rollback,
     and the AWS CLI command the operator can run.
   - **Operator steps:** changes the agent doesn't perform: starting a new
     backup or copy job (passes the backup role), deleting resources, and
     editing IAM or key policies. Give the command.
   - **Prevent:** the control that stops a repeat, such as an alarm on failed
     jobs, a key deletion or disable alarm, or an SCP.
9. **Ruled out:** the paths and checks that didn't explain the failure.

Unclassified: keep "Failure class: Unclassified", list the candidate causes
with the check that would confirm or rule out each one, and recommend
escalation to the backup administrator. Don't guess.

In chat, return the same nine parts in one reply.

## Step 6: Validate Against the AWS Backup Developer Guide

Load [references/aws-backup-docs.md](references/aws-backup-docs.md). Check the
draft against it before anyone sees it.

1. List every statement in the draft about how AWS Backup behaves, for example
   "EFS backups use the vault key", "a locked vault rejects jobs outside its
   retention range", or "both accounts must be in the same organization".
2. Match each statement to a row in the reference file. If you can open AWS
   documentation during the task, open the linked page and confirm it there.
3. For each statement:
   - **Confirmed:** keep it, and cite the page title and URL (taken from
     the reference file) on the Documented behavior line.
   - **Contradicted:** remove it, and revisit the failure class. A cause that
     rests on a contradicted statement isn't proven.
   - **Not found:** keep it only if an API result in this session shows it,
     and label it "Observed in this account, not confirmed in documentation".
     Otherwise remove it.
4. Keep the two kinds of evidence apart. Documentation explains behavior.
   Proof comes only from API results and CloudTrail events in this session.
   Never copy example values, ARNs, or messages from documentation into Proof.
5. Check that every status message you quote is the exact message from the job,
   not a similar message from documentation or the signature table.

## Step 7: Check the Draft Before Presenting It

- Every value in Proof, Timeline, Blast radius, and Exposure came from an API
  call in this session, in the owning account and Region, with its time.
- The failure class matches the evidence, and the paths before it in the
  check order are listed under Ruled out.
- Documented behavior cites an AWS Backup Developer Guide page, and no
  statement in the draft was contradicted in Step 6.
- The proposed change targets the key, role, vault, or plan that the Proof
  names, and the Now fix is a single operation with a rollback.
- No delete, job start, or policy edit is proposed as a directed action.
- Exposure is stated, even when the answer is "no recovery point exists".
- Every API that failed or wasn't called is listed under Gaps.

---

## Critical Rules

- **Read-only.** Propose changes with the exact operation, target, rollback,
  and CLI command. They run only as directed actions that an operator
  approves. A typed "approve" in chat isn't approval.
- **Don't decide intent.** Never conclude that a change was a test, planned,
  or harmless because of resource names, tags, or timing. Report the principal
  and time, and propose the fix. If a change record or ticket says the change
  was planned, quote it under Proof and still give the fix.
- **Prove, don't infer.** A cause needs a CloudTrail event or a configuration
  value. A status message alone is a symptom.
- **Validate against the documentation.** Every statement about AWS Backup
  behavior is confirmed against the AWS Backup Developer Guide, or labeled as
  observed only. Don't present unconfirmed behavior as fact.
- **Owning account first.** Investigate where the job ran. For a copy job, the
  destination account is a separate check.
- **One cause, then context.** Name the primary cause. Put other true findings
  under Blast radius or a separate finding, not in the cause.
- **Escalate** when no path confirms a cause.
- **Redacted policy names.** CloudTrail can hide the name of a detached
  managed policy. Don't guess it silently. List the policies attached to the
  backup role and to `AWSBackupDefaultServiceRole` if it exists
  (`iam:ListAttachedRolePolicies`), name the one the default role has and this
  role lacks, and label it "inferred from the default service role".

## Gotchas

- In the EventBridge event, the account is the top-level `account` field.
- Amazon EBS backups use the volume's own key, not the vault key. In a test
  account, an EBS volume backup into a vault completed while the shared key was
  disabled, and an EFS backup into the same vault failed with "KMS key is
  disabled". A disabled key doesn't always produce a failed job.
- `AWSServiceRoleForBackup` is the service-linked role. Backup jobs use the
  role in `iamRoleArn`, often `AWSBackupDefaultServiceRole` or a custom role.
- `ListRecoveryPointsByResource` without `ManagedByAWSBackupOnly` also lists
  snapshots that AWS Backup didn't create.
- `ListProtectedResources` keeps listing deleted resources.
- A copy action without its own lifecycle inherits the source lifecycle, which
  can fall outside the destination vault's lock range.
- CloudTrail `LookupEvents` covers 90 days of management events in one Region.
  A configuration wrong from the start has no change event; say so.

## Error Handling

If an API returns AccessDenied or a throttling error, record it under Gaps
with the API name and continue. If the owning account isn't connected, report
that the investigation can't proceed there and stop after Step 1.

## References

- [references/path-job-could-not-run.md](references/path-job-could-not-run.md), [path-backup-role.md](references/path-backup-role.md), [path-encryption-key.md](references/path-encryption-key.md), [path-copy-destination.md](references/path-copy-destination.md), [path-vault-lock-retention.md](references/path-vault-lock-retention.md): one investigation path each
- [references/failure-signatures.md](references/failure-signatures.md): status messages, path, first check, source
- [references/cloudtrail-events-by-path.md](references/cloudtrail-events-by-path.md): change events to search, by path
- [references/copy-prerequisites.md](references/copy-prerequisites.md): key policy and vault access policy for copies
- [references/backup-limits-and-thresholds.md](references/backup-limits-and-thresholds.md): windows, quotas, Vault Lock and cold storage rules
- [references/data-collection.md](references/data-collection.md): read-only APIs per step and their IAM actions
- [references/aws-backup-docs.md](references/aws-backup-docs.md): AWS Backup Developer Guide pages and documented behavior, by failure class
