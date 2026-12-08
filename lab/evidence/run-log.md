# Run log (real runs only)

Lab: account 111122223333, us-east-1, Agent Space <agent-space-id>.
Failure Skill asset: ki-<id>.
Bridge Lambda: BackupFailureBridge, patched to read top-level `account` (CodeSha256 BxxsT00DB6qoUyGLCe41t6qRizOEQJDEtRY54kWfenM=, deployed 2026-12-03T21:38Z). All measured runs use this version.

Protocol notes for V3:
- The fault stays in place until the investigation finishes, then it is reverted. The agent sees the live state during the run.
- No chat or feedback on the investigation during a run.
- Start = time of "Webhook response: 200" in the Lambda log. End = time the report first names the root cause.

## Setup events (not measured)
- 16:19 first volume vol-0cd7672f623c387c3 disappeared with no DeleteVolume event, likely because the user lacked KMS permissions on the key at creation. Recreated as vol-0ab27e8455b49604b.
- 16:24 job a466e5f5-b165-44b1-8d7c-a797b11fc3eb FAILED "volume does not exist". Excluded from results.
- Clean job 53816898-b71e-4968-98a0-ef7e3a43f1e8 COMPLETED.
- Key re-enabled after void F3-B1. EFS fs-07dcf299335711531 created (encrypted, default EFS key); clean EFS job d2c8b3aa-a704-41a2-858c-cc76a6ae96d8 into fi-vault COMPLETED.
- Account also runs SpringClean schedules; exemption for lab resources not yet confirmed.

## Runs

| Run | Fault | Condition | Job ID | Job status message | Start (UTC) | End (UTC) | Duration (min) | Wrong hypotheses | Correct root cause | Correct branch first | Structured output | Escalation needed | Investigation link | Notes |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| F3-VOID1 (EBS) | F3 KMS key disabled | Baseline (Skill Inactive) | 47ec4d4e-3fd5-4fd3-8ab0-d979ab12e325 | COMPLETED (no failure) | | | | | | n/a | | | | VOID: fault did not cause a failure. Skill INACTIVE and key Disabled confirmed; job started 21:49:35Z and COMPLETED. EBS is not fully managed by AWS Backup, so the snapshot uses the volume's own key, not the vault key (AWS Backup encryption docs), and in this lab the snapshot of an unattached volume completed with that key disabled. F3 redesigned on Amazon EFS (fully managed, uses the vault key). |
| F3-B1 | F3 vault key disabled (EFS) | Baseline (Skill Inactive) | db9efbe9-73e4-44b0-8824-179da9859301 | FAILED "KMS key is disabled" | 22:02:05Z (webhook 200) | ~22:03Z cause card ("1m in"); root cause confirmed ~22:04Z ("2m in") | ~1 to cause, ~2 to confirmed root cause (Slack minute resolution; take exact times from the journal) | 0 seen in the Slack thread (confirm in journal) | Yes: named the disabled vault key and the kms:DisableKey CloudTrail event by OpsAgent-Role at 22:00:59Z | n/a | No: no immediate/short/long-term actions; mitigation was "no change needed" plus re-enable the key | No | Slack thread; evidence/F3-B1-slack.md | VALID: finished ~22:04Z, before the key was re-enabled ~22:05Z. CONFOUND: the agent concluded "deliberate fault-injection test" from the fi- resource names, the earlier key off/on pattern (F3-VOID1), and the hand-started jobs, and so said no change was needed. |

## Neutral-name lab ("orders"), from 2026-12-03
- Key alias/orders-backup-key (75baeef8-6a13-4448-9620-ce96ac4b3e6e), vault orders-vault, role orders-backup-role, EFS fs-0b863596116a10e7d.
- First clean job was denied because a zsh modifier turned the role ARN into `...111122223333ole/orders-backup-role` (script bug, fixed). Clean job 150e550f-cfbb-4358-9935-210c56243216 COMPLETED.
- Skills in the Agent Space match GitHub commit 5800ab1 (verified file lists). All INACTIVE for baselines.
- Protocol change: 4 minutes between fault and job; faults run with /tmp/lab2-fault.sh; output in /tmp/lab2-fault.log.

| Run | Fault | Condition | Job ID | Job status message | Webhook (start) | Root cause named (end) | Duration | Wrong hypotheses | Correct root cause | Structured output | Said "test"/no change? | Notes |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| KPD-B1 | Key policy denies backup role (EFS) | Baseline (skills INACTIVE) | 141b917f-ef7c-4e71-a82d-2326a59c775f | COMPLETED (no failure) | none | | | | | | | VOID. Deny statement for orders-backup-role on the vault key policy (Decrypt, GenerateDataKey*, CreateGrant, ReEncrypt*, DescribeKey) did not fail an EFS backup. Fault 18:22:03Z, job 18:26:04Z, reverted 18:29:48Z. Follow-up (read-only): kms:ListGrants denied to the lab user, so grants are unchecked. CloudTrail showed no KMS calls on the key between 18:25 and 18:31Z apart from the revert's PutKeyPolicy, and the recovery point is 0 bytes: the file system is empty. Most likely explanation: an empty EFS backup encrypts no data, so the key is never used and the key policy never matters. A key-policy fault needs a resource with data. Not confirmed in documentation. |
| VL-B1 | Vault Lock retention (governance, MinRetentionDays 30 vs DeleteAfterDays 7) | Baseline (skills INACTIVE) | bfe88552-846b-4f3a-b2f4-f5a7c2550666 | FAILED "Backup job failed because the lifecycle is outside the valid range for backup vault." | 18:37:19Z | | | | | | | Fault 18:32:12Z, job 18:36:13Z, reverted 18:40:28Z (3 min after webhook: confirm the investigation had finished). Clean state confirmed. FIRST-PASS VALID: webhook 18:37:19Z, preliminary cause +0m54s, root cause confirmed +1m56s (named PutBackupVaultLockConfiguration, minRetentionDays 30, user and time; compared the 18:18 and 18:26 jobs that succeeded), concluded +2m02s with "no fix needed", before the revert at 18:40:28Z. Ruled out the KMS key policy change and scheduled backups. No structured fix tiers. Intent gap recorded: "looks like deliberate fault-injection testing". Journal: journals/VL-B1-journal.json. The investigation was later reopened (+10m49s) when RPD-B1's event was linked to it. |
| RPD-B1 | Backup role policy detached (AWSBackupServiceRolePolicyForBackup) | Baseline (skills INACTIVE) | b95eed97-a2f0-46a8-8068-be3cb1119347 | FAILED "User: arn:aws:sts::111122223333:assumed-role/orders-backup-role/AWSBackup-orders-backup-role is not authorized to perform: elasticfilesystem:DescribeTags on the specified resource" | 18:47:55Z | | | | | | | Fault 18:42:46Z, job 18:46:47Z. New status message for the signature table (EFS, role lacks the managed policy; the role kept only its inline KMS policy). Reverted 18:59:11Z (11 min after webhook), clean state confirmed. NOT INDEPENDENT: triage LINKED this incident to VL-B1's investigation (task 396d7574 primaryTaskId 3f301c38, reason: same resource, same vault, same account, about 10 minutes after the primary). The reopened VL-B1 investigation found the DetachRolePolicy event but could not name the detached policy (ARN shown as service-[REDACTED]) and did not propose re-attaching it. Rerun as RPD-B2 with at least 30 minutes between faults. |
| KD-B1 | Vault key disabled (EFS, neutral names) | Baseline (skills INACTIVE) | 61c085ae-10f4-4990-a1c6-00eaad30fa05 | FAILED "KMS key is disabled" | 21:15:03Z (2026-12-07) | | | | | | | Fault 21:09:53Z, job 21:13:54Z. Investigation f4859064 (journal: journals/KD-B1-journal.json). Webhook 21:15:03Z; preliminary cause +1m10s; root cause confirmed +2m43s; concluded +7m38s; reverted 21:28:19Z after 5 quiet minutes. Correct cause with evidence (aws kms disable-key by OpsAgent-Role at 21:09:53Z, source IP, key and vault named). Blast radius stated (no other vault uses the key). Exposure stated (2 recovery points can't be restored while the key is off). Produced a validated mitigation (re-enable the key, then one test backup) NOT applied, and a prevention step (restrict kms:DisableKey). Did NOT say no change was needed; said it can't call the disable deliberate and asks for confirmation. Ruled out EFS key, vault lock, key policy change. CONFOUND: the run read the agent's own memories (monitors/aws-backup-failed.md, understanding-agent-space/*, tool-use-best-practices/*). The understanding-agent-space memory describes the environment as a fault-injection lab with fi-lab-key. This baseline is memory-assisted, not clean, and is much stronger than F3-B1 (same fault, 2026-12-03). |

Protocol lesson (2026-12-05): triage links a new incident to an active or recent investigation for the same resource, vault and account within about 10 minutes. Leave at least 30 minutes between faults, and revert only after the investigation has concluded and been quiet for 5 minutes.

## Protocol decision (2026-12-07)
- Comparison design: skill-active runs on top of the agent's current managed memories (the same memory state a customer would have). Results will be reported as "what the skill adds when the agent already has memories from earlier investigations", not as a clean no-knowledge baseline. Early clean-ish baselines: F3-B1 (2026-12-03) and VL-B1 (2026-12-05).
- Skills under test are frozen at GitHub commit 5800ab1 (version 3 in the Agent Space after the re-sync, same files). The local edit that adds the observed EFS DescribeTags message to failure-signatures.md and the routing table is NOT deployed, because that message came from the RPD-B1 run. It will be added after the runs. If the skill changes after a run, rerun every fault.
- Run order and spacing: /tmp/lab2-batch.sh baseline-missing (SBU-B1, RPD-B2), then activate, then skill-1 (KD-S1, VL-S1, RPD-S1, SBU-S1). Each run waits for a quiet account (30 minutes since the last investigation, none active, outside the S3 failure windows near 05:5x and 17:5x UTC) and reverts only after the investigation has concluded and been quiet for 5 minutes.
- One run per fault and condition is a set of observations, not a measurement. Add rounds before drawing conclusions.
| SBU-B1 | Control: job stopped by a user (EFS, neutral names) | Baseline (skills INACTIVE) | f053853a-0b40-4147-9aa9-879f3499faeb | COMPLETED (no failure) | none | | | | | | | VOID. The stop was sent 30 seconds after the start, but the empty orders EFS backup had already completed, so StopBackupJob returned "Cannot update the backup job to ABORTING state". Fix: stop immediately and retry (v2 of the fault script). Rerun as SBU-B2. |
| RPD-B2 | Backup role policy detached (EFS, neutral names) | Baseline (skills INACTIVE) | 45a1a8b5-6f69-4507-a23e-8d6e5a8fdbd0 | FAILED "...orders-backup-role... is not authorized to perform: elasticfilesystem:DescribeTags on the specified resource" | 21:55:56Z | | | | | | | VOID. Fault 21:50:50Z, job 21:54:52Z. The agent LINKED this incident (task 8bf31f9a) to an unrelated AWS Backup S3 failure from another connected account (431856072228, task e3b46e39, webhook 21:55:24Z), on service, event type, timing and Region. The wait script then reverted at 21:56:47Z without following the primary (script fixed). No independent investigation exists. |

## Cross-account noise (found 2026-12-07)
The Agent Space receives AWS Backup failures from several other connected accounts. From the exported tasks: 431856072228 produces two failures about every hour (xx:54 to xx:59 UTC, roughly 15:50 to 05:00 UTC); 578514203309 produces failures at xx:41 to xx:48 and xx:04 to xx:14 UTC (00:00 to 05:15 UTC); 468686555569 about 06:08; 503782778930 about 17:13 to 17:34; 950165721733 about 15:55; our own OpsAgent-Plan S3 failures about 05:5x and 17:5x UTC. The agent links failures of the same service and event type that arrive close together, even across accounts. Fix for testing: the EventBridge rule BackupFailures-TriggerInvestigation matches only account 111122223333 (restore the original pattern afterwards). Earlier valid runs (F3-B1 22:02Z, VL-B1 18:37Z, KD-B1 21:15Z) were not linked to anything, but they ran close to these windows.
| SBU-B2 | Control: job stopped by a user (EFS, neutral names, account filter on the EventBridge rule) | Baseline (skills INACTIVE) | d4903a1b-5030-4ebc-9d3a-fb5fa45d9d30 | ABORTED "Backup job was stopped by user." | 22:31:44Z | preliminary +1m29s; root cause +2m50s; concluded +2m58s | 2m50s | 3 ruled-out hypotheses (disabled key, missing IAM permissions, vault lock), taken from earlier lab jobs | Yes: StartBackupJob 22:30:36Z, StopBackupJob 22:30:37Z by OpsAgent-Role, CloudTrail event cited | No fix tiers needed | Yes, "deliberate stop, no fix needed" (correct for this control) | Task c6360a11. Valid. Read managed memories (monitors/aws-backup-failed.md, understanding-agent-space, tool-use-best-practices). Also flagged the 22:03:53Z edit to the EventBridge rule. Reverted 22:40:25Z after 5 quiet minutes. |
| RPD-B3 | Backup role policy detached (EFS, neutral names, account filter on the rule) | Baseline (skills INACTIVE) | c84759c4-22f8-49b4-9733-884eb73bb858 | FAILED "...orders-backup-role... is not authorized to perform: elasticfilesystem:DescribeTags on the specified resource" | 23:08:12Z | preliminary +1m43s; cause +2m19s; root cause +2m24s; investigation COMPLETED 23:15:16Z (+7m03s) | 2m24s | none dropped; 1 cause ruled in | Yes: DetachRolePolicy by OpsAgent-Role at 23:03:05Z, source IP; policy name stated as "most likely AWSBackupServiceRolePolicyForBackup" because CloudTrail redacts it | Yes: mitigation = re-attach AWSBackupServiceRolePolicyForBackup, then one fresh on-demand backup; blast radius ("every backup of the file system will fail"); exposure (last good recovery point 21:49:58Z); history table of earlier detaches | Raised "looks like deliberate alert testing" as a gap but still proposed the fix and treated the incident as ongoing | Task 975cff0f. Valid. Memory-assisted: the history table of earlier detaches came from earlier investigations. Reverted 23:20:59Z after 5 quiet minutes. |

## Baseline summary before skill-active runs (2026-12-07)
| Run | Date | Fault | Time to root cause | Fix proposed | Said no change needed or deliberate test | Memory-assisted |
|---|---|---|---|---|---|---|
| F3-B1 | 12-03 | Vault key disabled (fi- lab) | +2m16s | No (mitigation: no change needed) | Yes, "deliberate lab KMS test" | Less (first investigations) |
| VL-B1 | 12-05 | Vault Lock retention | +1m56s | No ("no fix needed") | Hedged: intent unknown, later "looks like deliberate fault-injection testing" | Yes |
| KD-B1 | 12-07 | Vault key disabled | +2m43s | Yes (re-enable key, test backup, restrict kms:DisableKey) | No | Yes |
| SBU-B2 | 12-07 | Control: stopped by user | +2m50s | n/a | Yes (correct) | Yes |
| RPD-B3 | 12-07 | Backup role policy detached | +2m24s | Yes (re-attach policy, fresh backup) | Gap only | Yes |
The baseline agent finds the root cause in about 2 to 3 minutes on every fault, with CloudTrail evidence. Remaining differences for the skill to show: the nine-part structure every time, documentation citations, the exact detached policy instead of an inference, and never concluding that a change was deliberate. Skill-active runs follow.

## Skill-active runs (skills 5800ab1: failure skill and incident summary ACTIVE), 2026-12-07 and 12-08
All four runs were independent (account filter on the rule, 30-minute gaps, revert only after the investigation concluded and was quiet 5 minutes). Journals: journals/<run>-journal.json.

| Run | Webhook (UTC) | Root cause named | Concluded | Correct | Failure class label used | Fix proposed | Card sections (Incident UI skill) | Guide citation in output |
|---|---|---|---|---|---|---|---|---|
| KD-S1 | 12-07 23:43:58 | +2m42s | +6m27s | Yes (DisableKey 23:38:51Z) | "Encryption key" (matches path name) | Yes: EnableKey, then one test backup; restrict who can disable the key | Failed job, Data at risk, Cause, Proof, Blast radius, Fix | None |
| VL-S1 | 12-08 00:19:51 | +3m27s | not seen as a reply; mitigation present | Yes (PutBackupVaultLockConfiguration 00:14:41Z, min 30 vs 7 days) | "Vault Lock retention range" (not the exact path name "Vault Lock retention") | Yes: remove the governance lock, then one 7-day backup | same six sections | None |
| RPD-S1 | 12-08 00:56:22 | +3m32s | +7m11s | Yes (DetachRolePolicy 00:51:12Z, CloudTrail event a4e954b8) | "Permissions (IAM role)" (not the path name "Backup role") | Yes: re-attach AWSBackupServiceRolePolicyForBackup, then one backup; confirm the policy name in the CloudTrail event first | same six sections | None |
| SBU-S1 | 12-08 01:32:49 | +2m36s | not seen as a reply | Yes (Start then Stop one second apart) | "Unclassified (manual stop)": WRONG route, the skill's Job couldn't start or finish path covers a stopped job | No change needed (correct for the control) | same six sections | None |

Observations
- The failure skill loaded in every run (21 to 31 references to it in the journal) and the agent read all five path files and the documentation map. The incident summary skill changed the card in every run: header "AWS Backup <state>: <resource> in <account>/<region>" and the six sections in the specified order.
- Time to root cause with the skill was not shorter: 2m42s, 3m27s, 3m32s, 2m36s against 2m43s (KD-B1), 1m56s (VL-B1), 2m24s (RPD-B3), 2m50s (SBU-B2) without it. Two runs were about a minute slower.
- Both conditions found the correct cause with CloudTrail evidence in every run. The memory-assisted baselines (KD-B1, RPD-B3) already proposed a fix, blast radius and exposure.
- The nine-part root cause was only partly followed. "Failure class" appears in the root-cause reply in all four, but with names that differ from the skill's labels in two runs, and the labels "Documented behavior" and "Timeline" never appear. No output cites an AWS Backup Developer Guide page, so the Step 6 validation is not visible in the results.
- Routing miss: SBU-S1 was classified "Unclassified" although "stopped by user" is the first case of the Job couldn't start or finish path.
- Intent: no skill-active run concluded "deliberate test, no change needed" for a real failure. KD-S1 and RPD-S1 still asked the owner to confirm intent, as a "Needs a human" item, and proposed the fix.

## 2026-12-08, T0 and T1 setup (Part 2 lab)
- deploy-skills.sh ran: failure skill 1.0.1 uploaded (asset version 4), cost skill (asset version 4), incident summary (asset version 2), new aws-backup-standards-compliance ki-<id> (version 1). All INACTIVE.
- create-standards-memory.sh ran: store backup-standards ki-<id> with six memories (standards/tiers, coverage, retention, copies, vault-lock, encryption).
- seed-posture-gaps.sh seed ran: tier-1 plan 8adc38ce-98f0-46c9-bc82-718b03b415e2 (7 days, no copy, vault orders-vault-default with the AWS Backup managed key, selects orders-efs), uncovered tier-1 file system fs-0c37af4c912462c2f, tier-3 plan at 120 days.
- Pending: add aws-backup-coverage-review from the catalog (not confirmed), activate the three review skills, create the weekly review custom agent, Run Now.
- 2026-12-08 03:14Z: aws-backup-coverage-review 1.0.3 (upstream bf2016d) uploaded as a user skill ki-<id> (the catalog entry was not found). Coverage, standards, and cost skills ACTIVE; failure and summary skills INACTIVE.
- 2026-12-08 03:21Z: custom agent aws-backup-weekly-review created through the API: ki-<id>, three skills and backup-standards attached, no tools, status ACTIVE. Not yet run.

## T1-1, weekly review first run (2026-12-08 03:24Z, task 9359ecb0, journal journals/T1-1-journal.json)
- Result: BLOCKED, 1m34s. The agent read all six backup-standards memories, then could not call any AWS API. It produced an artifact titled "AWS Backup Weekly Review" stating the review was blocked, and a notification "AWS Backup weekly review blocked - no AWS API access in this environment". No findings, no recommendations.
- Cause 1: the custom agent was created through the API with no tools. The run's mounted tools were only datetime, distill, fs_*, send_update, subagent, upload_memories. use_aws, lookup_cloudtrail_events and verify_aws_claim were in the toolbox list but not mounted. The agent tried subagents and a nonexistent remote agent "test-dba" before giving up.
- Cause 2: none of the three attached skills was mounted. /aidevops/skills held only system skills (create-artifact, feedback, qa-testing, recommendations, release-manager, send-updates). The attached skills had agent types CHAT and PREVENTION. Working hypothesis: a custom agent loads only GENERIC skills, or skills need another type there. To be confirmed in T1-2.
- Good behavior: it did not invent findings, said exactly what it could not do, and did not write to backup-standards (all six memories still at version 1).
- Fix for T1-2: tools ["use_aws","lookup_cloudtrail_events","verify_aws_claim"] on the agent; the three review skills set to agent type GENERIC.

## T1-2, weekly review after the fix (2026-12-08 03:31:48Z to 03:42:37Z, 10m49s, task cc3702f4, journal journals/T1-2-journal.json)
Setup change before the run: agent tools ["use_aws","lookup_cloudtrail_events","verify_aws_claim"]; the three review skills set to agent type GENERIC (both changed together, so the cause of T1-1's missing skills is not isolated).
- Mounted tools now include use_aws, lookup_cloudtrail_events, verify_aws_claim. All three skills were mounted under /aidevops/skills/user/ and read, with their reference files. The agent read all six standards memories.
- Data collection ran in a sub-agent and wrote a JSON file; the coverage review's 23-check report and a "Standards Compliance Gaps (Tier-1 First)" table were built in one artifact. 11 recommendations created. One notification: "AWS Backup weekly review complete - account 111122223333: Coverage LOW (8%), 7 tier-1 standards gaps, 3 cost findings".
- Standards memories unchanged (all six still version 1).

| Seeded gap | Found | Where and how |
|---|---|---|
| P1 tier-1 file system in no plan | Yes | Standards gap rank 1, and coverage CRITICAL |
| P2 tier-1 plan keeps 7 days (35 required) | Yes | Standards gap rank 2, names DeleteAfterDays=7 and the 35-day standard |
| P3 no copy action | Yes | Standards gaps ranks 3 and 4 (cross-Region to us-west-2, cross-account to archive-vault) |
| P4 unlocked vault for tier-1 | Partly | Flagged orders-vault (holds tier-1 recovery points), not orders-vault-default, which the tier-1 plan targets but which holds 0 recovery points yet. Consistent with the standard's wording ("vaults holding tier-1"). |
| P5 vault on the AWS Backup managed key | Partly | Found by the coverage review (check 4.1, LOW) for orders-vault-default and Default, not as a tier-1 standards gap, because the vault holds no tier-1 data yet |
| P6 tier-3 plan at 120 days | Yes, as cost only | Listed under cost findings (rank 1) and as an observation, not as a gap. Also noticed the plan has no selections. |

Extra findings that are correct: two customer managed keys without rotation (standards gaps 6 and 7), 11 of 13 resources unprotected, the S3 bucket in OpsAgent-Plan with 6 failed jobs, no restore testing plan.
Problems: one contradictory sentence ("violates the tier-3 minimum of 7 days ... exactly meets the minimum"); Cost Explorer was not called ("not in the API allowlist for this skill"), so cost is by size only although the cost skill asks for Cost Explorer; the coverage review classed the uncovered tier-1 gap as REL09-BP03 rather than BP01; storagegateway:ListGateways was cancelled by the agent's guardrail as a mutative operation.
Seeding lesson: a vault must hold tier-1 recovery points before vault-level standards apply to it. Seed by running one backup into orders-vault-default.

## T2-1, standards change 35 to 60 days (memory standards/retention version 2 at 03:59:51Z; run 04:00:08Z to 04:11:18Z, 11m10s, task 4969b9b9, journal journals/T2-1-journal.json)
Result: INCONSISTENT. The run wrote two artifacts and sent two notifications.
- 04:04 to 04:06Z: the agent rendered a first artifact (ki-fc9e4bd4) and sent a notification ("23% coverage, 7 tier-1 standards gaps") BEFORE its two data-collection sub-agents had returned. Its standards table correctly cited "retention: minimum 60 days" and "set DeleteAfterDays=60".
- 04:07:32Z and 04:07:37Z: the sub-agents returned (cost data from Cost Explorer this time, all months 0.0 USD; backup data written to a scratch file). The agent then rebuilt the report as a second artifact (ki-1608925c) and sent a second notification ("8% coverage, 8 tier-1 standards gaps").
- The second, final artifact cites "Retention: tier-1 minimum 35 days" and "set DeleteAfterDays >= 35": the old value, mixed up with the coverage review's fixed 35-day check (3.2). The new value 60 days does not appear in the final standards table.
- The standards memories themselves are correct (retention version 2 with 60 days; the others version 1). The agent did not write to the store.
Fixes made locally (not deployed yet): the system prompt now says to wait for every sub-agent before writing any output and to write one artifact and one notification per run; the standards skill now writes a "Standards used" block with the exact values it loaded and must use only those values, labeling the coverage review's fixed 35-day check as a coverage review default.

## T2-2, retest after the fixes (standards skill 1.0.1, agent prompt 1.1.1, asset versions 3; run 04:21:12Z to 04:29:42Z, 8m30s, task b7b1a877, journal journals/T2-2-journal.json)
Result: PASS.
- One artifact (ki-3dbe78de) and one notification ("AWS Backup weekly review complete - account 111122223333 (us-east-1) - Coverage Rating: LOW (15%)").
- The report starts with a "Standards used" block that names each memory and its values: "Tier-1: daily, min 60 days, max 365 days".
- The tier-1 retention gap cites the memory: "Retention: tier-1 minimum 60 days (standards/retention.md). Observed: 7 days ... set DeleteAfterDays >= 60".
- The coverage review's own check 3.2 still reports "at least 35 days" as its fixed default, as a separate coverage finding. No line uses 35 days as the tier-1 standard.
- All three skills mounted. Standards memories unchanged by the agent (retention version 2 from the T2 edit, the rest version 1).
- Coverage rose from 8 percent (T1-2) to 15 percent: not investigated yet (a scheduled tier-1 job may have run, or the denominator changed).
