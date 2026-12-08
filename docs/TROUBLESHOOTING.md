# Troubleshooting

Each item was seen in the lab. Symptoms are what you observe; fixes are what worked.

| Symptom | Cause | Fix |
|---|---|---|
| Weekly review ends in about a minute and reports it cannot call any AWS API | The custom agent has no tools. The form has no tools field. | Assign `use_aws`, `lookup_cloudtrail_events`, and `verify_aws_claim` in Chat or through the Asset API (`lab/scripts/lab2-fix-review-agent.sh`). |
| The agent doesn't use the review skills, only system skills | Skills typed On-demand or Evaluation weren't mounted for the custom agent | Set the three review skills to the **Generic** agent type and make sure they are Active. |
| Two reports or two notifications for one run, the first with partial data | The agent published before its sub-agents returned | Keep the prompt line that makes it wait for every sub-agent and publish once (`SYSTEM_PROMPT.md`, rule 7). |
| A report cites the old standard after you changed memory | In one lab run (T2-1) the agent published a premature report before its sub-agents returned, and it cited the old value | Standards compliance 1.0.1 prints a **Standards used** block and uses only those values. Check it against the memory version, and keep the wait-for-sub-agents rule. |
| `backup-standards` memories changed after a run | Attached custom stores are writable | Keep the "never write" limit in the prompt and compare memory versions after each run. |
| The coverage percentage differs between runs | Whether Stale resources count as covered isn't defined by the community skill | Compare states per resource rather than the percentage. |
| `storagegateway:ListGateways` or `backup:ListRestoreTestingPlans` is reported as a tooling failure | The agent guardrail cancelled the call as mutating | Treat as "not reviewed" and check those services by hand. |
| An investigation links unrelated failures from other accounts | Other connected accounts fail about every hour and the agent links nearby failures | While testing, limit the EventBridge rule with an `"account"` filter and space faults 30 or more minutes apart. |
| An EFS backup never uses the key you disabled | Empty EFS backups don't use the key | Use a resource that holds data for key tests. EBS backups use the volume's key. |
| A fault run called a resource "a test" and proposed no change | Resource names like `fi-` looked like fault injection | Use realistic names in the lab. |
| `update-agent-space --preferences` is rejected | CLI 2.35.11 has no such option | Turn on Agent Actions in the console. |
| Script exits `WRONG ACCOUNT - stopping` | `LAB_ACCOUNT` doesn't match the profile's account | Fix `~/.backup-lab.env` or the profile. This check is deliberate. |
| zsh turns `$ACCT:role` into a broken ARN | zsh treats `:r` as a modifier | Write `${ACCT}:role`. |
| About 30 recommendations remain after testing | Recommendations can't be deleted | Expected. Use a dedicated Agent Space for tests. |
