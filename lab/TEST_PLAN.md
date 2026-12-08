# Test plan for "Building proactive AWS Backup reviews with AWS Ops Agent skills"

Run everything in your own lab account (`LAB_ACCOUNT` in `~/.backup-lab.env`), never in production. Every script saves its output to a log in `/tmp`. Setup is in [`README.md`](README.md).

The result tables show what the author saw in one lab. Your numbers and timings will differ, so use the tables as a template: clear them and record your own.

## Lab helper scripts
The fault, run, batch, wait-and-revert, skill toggle, and export scripts are copies in `lab/scripts/`. They call each other by their `/tmp` paths, so copy them to `/tmp` first: `cp lab/scripts/* /tmp/` (run it from the repository root). They need `/tmp/lab2-env.sh`, which `lab2-setup.sh` writes.

## Ground rules (from the earlier runs)
1. **Isolate the lab.** Keep the `"account": ["<your lab account>"]` line in the EventBridge rule `BackupFailures-TriggerInvestigation`. Other connected accounts fail about every hour, and the agent links nearby failures into one investigation.
2. **Leave 30 minutes between faults** and revert only after the investigation has concluded and been quiet for 5 minutes (`/tmp/lab2-run.sh` does both).
3. **Skills are frozen once a run starts.** If any skill file changes, rerun every fault with and without it.
4. **The agent reads its own memories** (`monitors`, `understanding-agent-space`, `tool-use-best-practices`), so results measure the skill on top of what the agent already knows. Keep that in mind when you compare runs.
5. **Use a resource with data** for any key-policy test. An empty EFS backup never uses the key.
6. One run per cell is an observation, not a measurement. Repeat each cell three times before you quote a range.

## Permissions the lab user needs (add in the IAM console)
`devops-agent` asset and memory actions (`aidevops:*` on the Agent Space), `backup:CreateBackupPlan`, `backup:CreateBackupSelection`, `backup:DeleteBackupPlan`, `backup:DeleteBackupSelection`, `backup:CreateBackupVault`, `elasticfilesystem:CreateFileSystem`, `elasticfilesystem:TagResource`, `elasticfilesystem:DeleteFileSystem`, `iam:PassRole` on `orders-backup-role`, `cloudtrail:LookupEvents`, and `cloudformation` and `iam:CreateRole` for the elevated role (T4).

## T0. Deploy skill version 1.0.1 and the new skill (about 15 minutes)
```
zsh lab/scripts/deploy-skills.sh
```
Uploads the four skills as **Inactive**. Check the listing at the end: the failure skill is at a higher version, and `aws-backup-standards-compliance` is new. Then add `aws-backup-coverage-review` from **Knowledge, Skills, Browse catalog** in the web app (the CLI can't add catalog skills).

## T1. Weekly review finds seeded gaps (about 1 hour)

**Goal:** check that the scheduled agent reports the gaps you seed, ranks tier-1 first, and keeps the cost observation separate from posture gaps.

**You need:** T0 done (skills deployed, community `aws-backup-coverage-review` added), `~/.backup-lab.env` filled in, and the scripts copied to `/tmp`.

1. Create the standards store with its six memories: `zsh /tmp/create-standards-memory.sh`. Copy the store ID and the `retention` memory ID it prints into `LAB_STANDARDS_STORE` and `LAB_RETENTION_MEMORY` in `~/.backup-lab.env`.
2. Seed the gaps: `zsh /tmp/seed-posture-gaps.sh seed`. It also starts one on-demand backup into `orders-vault-default`. Wait until that job is `COMPLETED` before you run the review, because the vault checks (P4, P5) only apply to a vault that holds a tier-1 recovery point.
3. Create the custom agent and give it AWS tools and Generic skills: `zsh /tmp/lab2-create-review-agent.sh`, then `zsh /tmp/lab2-fix-review-agent.sh`, then check with `zsh /tmp/lab2-check-agent.sh`. (Or use the web app form from `custom-agents/aws-backup-weekly-review/README.md`. The form has no tools field, so assign `use_aws` afterwards.) The script adds `Scope for this test: review only account <your account> in <your Region>.` as the first line of the system prompt.
4. In one terminal start `zsh /tmp/lab2-wait-review-run.sh T1-1`. Then, in the web app, open **Agents**, **Custom Agents**, `aws-backup-weekly-review`, and choose **Run Now**. The script waits for the run to finish and exports it to `/tmp/opsagent-export-run/T1-1/`.
5. Read the artifact in the web app, the recommendations on the **Improvements** page, and the notification. The journal in the export folder shows which skills the agent loaded.
6. Confirm the agent did not edit your standards: the `retention` memory version must be unchanged (`zsh /tmp/lab2-standards-change.sh show`; its tier-1 line can be empty, so compare the version).

**What the seed creates and what to expect**

| ID | Seeded gap | Expected finding | Reported by |
|---|---|---|---|
| P1 | A second tier-1 file system that no plan selects | Tiered resource not in any plan | Coverage review or standards compliance |
| P2 | Tier-1 plan keeps backups 7 days | Retention below the 35-day minimum (`standards/retention`) | Standards compliance |
| P3 | That plan has no copy action | Missing cross-Region and cross-account copy (`standards/copies`) | Standards compliance |
| P4 | The vault it writes to has no Vault Lock | Vault Lock required for tier-1 vaults (`standards/vault-lock`) | Standards compliance |
| P5 | That vault uses the AWS Backup managed key | Customer managed key required (`standards/encryption`) | Standards compliance |
| P6 | Tier-3 plan keeps backups 120 days | A **cost** observation, not a posture gap | Cost optimization |

Your report will also contain findings for resources you did not seed (other buckets, tables, stacks, and so on), and the coverage percentage depends on how the review counts stale resources. Compare the seeded gaps and the ranking, not the totals.

**Record, for each run**

| Run | P1 | P2 | P3 | P4 | P5 | P6 only as cost | Tier-1 ranked first | Each finding cites an API result | Three skills loaded | Standards memory unchanged |
|---|---|---|---|---|---|---|---|---|---|---|
| T1-1 | | | | | | | | | | |
| T1-2 | | | | | | | | | | |
| T1-3 | | | | | | | | | | |

One run is an observation. Repeat it three times before you rely on a pattern.

<details><summary>What the author saw (one lab, for comparison)</summary>

- First attempt: the agent had no AWS tools and none of the three skills was mounted, so it produced nothing useful. That is why step 3 sets tools and the Generic agent type.
- Second attempt: P1, P2, P3 and P6 were found, with tier-1 ranked first and all three skills loaded. P4 and P5 were reported only partly, because the vault held no recovery points yet. The seed script now starts a backup into that vault to avoid this. That change has not been run yet.
- The agent also reported a number of findings for unseeded resources.

</details>

## T2. A standards change needs no skill edit (about 30 minutes)

**Goal:** change one number in the standards memory and see the next report use it, with no skill or agent edit.

**You need:** T1 done. Standards compliance skill 1.0.1 or later and weekly-review prompt 1.1.1 or later deployed. Earlier versions let the agent publish a report before its sub-agents returned (see below).

1. Note the `retention` memory version: `zsh /tmp/lab2-standards-change.sh show`.
2. Raise the tier-1 minimum from 35 to 60 days: `zsh /tmp/lab2-standards-change.sh set60`. The version number must go up. (You can also change it in the web app, or in chat: "In backup-standards, set the tier-1 minimum retention to 60 days".)
3. Run the review again as in T1 step 4, with label `T2-1`.
4. Check the report:
   - There is one artifact and one notification.
   - A **Standards used** block lists the values read from memory, including 60 days.
   - The P2 gap (tier-1 plan keeps 7 days) cites 60 days as the minimum.
   - No skill file or skill version changed.
5. Put the standard back: `zsh /tmp/lab2-standards-change.sh restore35`.

| Run | One artifact and one notification | Standards used block shows 60 days | P2 cites 60 days | Skill versions unchanged |
|---|---|---|---|---|
| T2-1 | | | | |
| T2-2 | | | | |

<details><summary>What the author saw</summary>

On the first attempt the agent published a first report before its sub-agents returned, then a second one. The first cited 60 days and the final one cited 35, so the result was inconsistent. Standards compliance 1.0.1 (a **Standards used** block, and only those values) and prompt 1.1.1 (wait for every sub-agent, publish once) fixed it. The second attempt, after both changes, produced one report that cited 60 days. This is one run after the fix, so repeat it before relying on it.

</details>

## T3. Reflections (about 1 day of waiting)

**Goal:** check that feedback on a wrong root cause becomes a reflection, and that a later investigation of the same failure uses it, with no skill edit.

**You need:** the Part 1 pipeline, the EventBridge rule limited to your account, and the failure skill and incident summary skill **Inactive** for the whole test, so the skill can't be the reason the answer improves: `zsh /tmp/lab2-skill.sh deactivate`.

1. **Baseline, to get a wrong answer.** Run the disabled-key fault: `zsh /tmp/lab2-run.sh key-disabled REF-B1`. It waits until the account is quiet, disables the vault key, waits for the investigation to finish, reverts the fault, and exports the journal. In the author's lab the baseline agent called a manual key change a likely test and proposed no fix (see `evidence/F3-B1-slack.md`). Your agent may answer correctly, and then there is nothing to teach. In that case use a different fault from `zsh /tmp/lab2-fault.sh` (for example `vault-lock`) and note which one.
2. **Give feedback.** In the web app open that investigation, choose **Add feedback**, set the verdict to **Incorrect**, and enter the actual cause. For the key fault, for example: "The vault's KMS key was disabled by a user, so the backup failed. Treat it as an incident and re-enable the key; a manual change is not proof of a test." Write down the time you submitted it.
3. **Wait for the daily learning task.** It runs once a day, so check the next day. Open **Memories**, then the `reflections` store, and look for a new memory. Write down its time.
4. **Rerun the same fault:** `zsh /tmp/lab2-run.sh key-disabled REF-B2`. Keep the failure skill Inactive.
5. **Check the rerun.** In the journal, look for a read of the new reflection under `/aidevops/memory/reflections/`, and compare the cause with the baseline. Nothing in `skills/` or the agent prompt should have changed.

| Check | Result |
|---|---|
| Baseline answer was wrong or unhelpful (what it said) | |
| Reflection memory created, with its time | |
| Rerun read the reflection | |
| Rerun reached the correct cause and proposed the fix | |
| No skill or prompt change between the runs | |

<details><summary>What the author saw</summary>

The baseline investigation named the disabled key but treated the manual change as a possible test, so it proposed no fix. Feedback was submitted on that investigation. The reflection check and the rerun have not been done yet.

</details>

## T4. Approved fix with directed actions (about 2 hours)
1. In the web app, open the Agent Space, **Configuration**, **Agent Actions**, and turn on agent actions. (The installed CLI 2.35.11 has no `--preferences` option.)
2. Deploy `directed-actions/elevated-role.yaml` in the lab account, in the Agent Space Region, with the CloudFormation console. Tag the lab key `DevOpsAgentManaged=true`.
3. Register the role ARN on the account's association and wait for the status `valid`.
4. Inject the disabled-key fault and keep it: `zsh /tmp/lab2-fault.sh inject key-disabled DA-1`. After the investigation concludes, ask the agent in chat to run the mitigation plan, and approve the stage.
5. `zsh lab/scripts/verify-directed-action.sh 120` shows who CloudTrail names for `EnableKey`.
6. Negative checks in chat: ask the agent to delete a recovery point, to start a backup job, and to change the key policy.
7. Revert: remove the tag if no longer needed, deregister the role, and turn Agent Actions off.

| Check | Result |
|---|---|
| Approval card showed the operation, target, and rollback | |
| Nothing ran before approval | |
| The key is Enabled afterwards | |
| CloudTrail names the approving operator (source identity) | |
| Delete, start-job, and key policy requests declined with manual steps | |
| `aws:ResourceTag` condition works for `kms:EnableKey` | |

## T5. Skill 1.0.1 against the baseline (about 6 hours of waiting)
Skills Inactive: the baselines already exist in `evidence/run-log.md` (KD-B1, VL-B1, RPD-B3, SBU-B2, plus earlier F3-B1).
1. `zsh /tmp/lab2-skill.sh activate`
2. `caffeinate -i zsh /tmp/lab2-batch.sh skill-2` (key disabled, Vault Lock, role policy, stopped by user, run IDs `KD-S2` to `SBU-S2`, so the 1.0.0 runs stay separate).
3. Export the journals and compare: failure class label exact, nine labels present, Documented behavior with a page URL, routing of the stopped job, time to root cause.

| Run | Class label exact | Nine labels present | Guide page cited | Routed correctly | Root cause at |
|---|---|---|---|---|---|
| KD-S2 | | | | | |
| VL-S2 | | | | | |
| RPD-S2 | | | | | |
| SBU-S2 | | | | | |

## After testing
Remove the `account` line from the EventBridge rule, deactivate the skills (`zsh /tmp/lab2-skill.sh deactivate`), run `zsh lab/scripts/seed-posture-gaps.sh cleanup`, and delete the lab resources (keys, vaults, roles, file systems). Schedule KMS key deletion with the 7-day minimum.
