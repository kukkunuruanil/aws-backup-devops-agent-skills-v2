# Skill set review: uniqueness and alignment with AWS guidance

Reviewed on 2026-12-03. Layout follows `aws/tools-for-devops-agent` (`skills/<name>/` with SKILL.md, README.md, CHANGELOG.md, references/, evals/; `custom-agents/<name>/` with SYSTEM_PROMPT.md).

## Sources reviewed

- AWS Ops Agent docs: Skills, Managing assets (agent type enum), Memories and Managed memories, Custom agent outputs, Connecting Slack (Incident UI customizes the card), Directed actions, Mitigation plans, Well-Architected optimization specialist.
- AWS blogs: Part 1 (published), AWS Ops Agent announcement, Best practices for writing AWS DevOps Agent skills, Extending AWS DevOps Agent with skills, MCP servers, custom agents, and connectors.
- `aws/tools-for-devops-agent`: CONTRIBUTING.md (publishing rules, eval layout, "check existing tools first", "test with and without the skill"), `agent-types.json`, `vocabulary.json`, and the 117 skills in `skills/` on 2026-12-03, reading `aws-backup-coverage-review`, `storage-ebs-operations`, and the descriptions of the storage, cost, and investigation skills.
- AWS managed policy `AIDevOpsAgentAccessPolicy`, to confirm every API the skills call is already allowed.

## Uniqueness against the community catalog

| Our skill | Closest catalog skill | Overlap | Decision |
|---|---|---|---|
| `aws-backup-failure-investigation` | `aws-backup-coverage-review` | None. Its description excludes "backup or restore job failure triage". No catalog skill investigates failed AWS Backup jobs. | **Keep.** Unique. |
| `aws-backup-cost-optimization` | `aws-backup-coverage-review`, `storage-ebs-operations` (EBS bill), `*-cost-optimization` skills for other services | Coverage review excludes "backup cost optimization". EBS operations covers the EBS bill, not AWS Backup storage. | **Keep.** Unique. Boundary stated in both directions. |
| `aws-backup-posture-evaluation` (V2) | `aws-backup-coverage-review` (1.0.3, 23 checks: opt-in, coverage, stale, frequency, 35-day retention, cross-Region and cross-account copies, locked vault, encryption, Vault Lock, restore testing, Audit Manager) | Almost complete | **Retire.** Use the catalog skill. The weekly custom agent now runs it. |
| `aws-backup-incident-summary` (new) | None for AWS Backup | None | **Add.** Uses the documented Incident UI agent type to shape the card. |

Possible contribution instead of a separate skill: org-specific retention and copy standards from a memory store could be proposed as an update to `aws-backup-coverage-review` (CONTRIBUTING.md: "a new tool might sometimes better fit as an update to an existing tool").

## Alignment with the guidance

| Guidance (source) | How the skills meet it |
|---|---|
| Description from the agent's point of view, with services, states, error strings, and symptoms (best practices blog) | Each description names job states, event names, and status messages, and says when not to use the skill |
| Decision logic, not a checklist of nouns (best practices blog) | Every path file has "Read the results" with the next step |
| Escape routes (best practices blog) | Each path names the next path. Unclassified lists candidates and escalates. |
| Target agent types (best practices blog, docs) | Failure: `INCIDENT_RCA, CHAT`. Summary: `INCIDENT_UI`. Cost: `CHAT, PREVENTION`. All values from `agent-types.json`. |
| Reference files for data, SKILL.md for logic (best practices blog) | Signatures, CloudTrail events, limits, copy prerequisites, data collection, cost rules in `references/` |
| Avoid conflicting and duplicate skills (best practices blog) | Coverage, failure, and cost boundaries are written in each description |
| Skill rot: `last_verified` (best practices blog) | Present in each SKILL.md |
| Procedures in skills, policy in memory (best practices blog, docs) | Retention and copy standards in `backup-standards` |
| Metadata block: author, version, summary, agent-types, aws-services, technical-domains (CONTRIBUTING.md) | Present. Checked locally: names match folders, descriptions 593 to 989 characters, versions 1.0.0, summaries under 200 characters, no unknown agent types, all services and domains in `vocabulary.json`, no flow collections or tabs, bodies under 500 lines. |
| README with non-production disclaimer, CHANGELOG (CONTRIBUTING.md) | Present for each skill and the custom agent |
| `evals/evals.json` with positive and negative cases (extending blog, CONTRIBUTING.md) | Failure: 5 positive, 2 negative. Cost: 1 positive, 2 negative. Summary: 1 positive. |
| Only findings, observations, and gaps reach the investigation summary (pattern in `storage-ebs-operations`) | Step 5 writes the full root cause into the finding, links evidence as observations |
| Read-only; directed actions need operator approval; agent refuses deletes and iam:PassRole operations (docs) | Critical Rules, and the Fix section separates proposals from operator steps |
| No extra IAM permissions | Every API is in `AIDevOpsAgentAccessPolicy` |
| Findings accurate, no wrong evidence (author requirement) | Step 6 checks every statement about AWS Backup behavior against the AWS Backup Developer Guide using `references/aws-backup-docs.md` (17 pages, each checked on 2026-12-03 to return the right page title, and the key sentences checked in the page text). Contradicted statements are removed; unconfirmed ones are labeled. Documentation is kept separate from Proof, and quoted status messages must be the job's exact message. This check also corrected the Copy destination path: `backup:CopyIntoBackupVault` must be in both the destination vault access policy and the role's identity policy. |

## Customized, structured RCA

The failure skill routes each failure to one of five named paths (one reference file each, summarized on one screen at the top of SKILL.md) and fixes the root cause finding to nine labeled parts: Failure class, Cause, Proof, Documented behavior, Timeline, Blast radius, Exposure, Fix (Now, Operator steps, Prevent), Ruled out. The incident summary skill shows Failed job, Data at risk, Cause, Proof, Blast radius, Fix on the card. Two rules come from the lab baseline run (F3-B1), where the agent found the cause but called it a deliberate test and proposed no change: "Don't decide intent" and "Don't add a severity of low because the resource looks like a test resource".

## Not verified yet

- None of the three skills has run with the skill active. Run the evals with and without each skill before publishing or contributing.
- Whether Incident UI skills apply the card sections exactly as written.
- Contribution to `aws/tools-for-devops-agent` needs the evaluation tool results (structure, best practices, functional) committed under `evals/`. AWS employees follow the internal guidelines for that tool.
- `metadata.author` is set to `kukkunuruanil`. Change it if the skills are contributed under a team.
