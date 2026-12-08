# Architecture and workflows

This page shows how the pieces in this repository fit together, what each one reads and writes, and what happens from a failed backup job to a fix. Part 1 of the series builds the event pipeline (a failed job starts an investigation). This repository adds the skills, memory, and agents that make the investigation structured and the reviews proactive.

## 1. The whole picture

```mermaid
flowchart LR
  subgraph Accounts["Member accounts"]
    BJ["AWS Backup job<br/>FAILED / ABORTED / EXPIRED"]
    EB1["EventBridge rule<br/>forwards event"]
    RO["Read-only investigation role<br/>(AIDevOpsAgentAccessPolicy)"]
    ER["Elevated role (optional)<br/>directed-actions/elevated-role.yaml"]
  end

  subgraph Admin["Delegated admin account (Part 1)"]
    EB2["EventBridge"] --> BR["Bridge Lambda<br/>docs/bridge-lambda"] --> WH["Agent webhook"]
  end

  subgraph Space["AWS Ops Agent: Agent Space"]
    direction TB
    INV["Investigation"]
    subgraph Skills["Skills (this repo, from GitHub)"]
      S1["aws-backup-failure-investigation<br/>INCIDENT_RCA, CHAT"]
      S2["aws-backup-incident-summary<br/>INCIDENT_UI"]
      S3["aws-backup-standards-compliance<br/>Generic"]
      S4["aws-backup-cost-optimization<br/>Generic"]
      S5["aws-backup-coverage-review<br/>community, Generic"]
    end
    MEM[("backup-standards<br/>memory store")]
    REF[("reflections<br/>learned from feedback")]
    WR["Custom agent<br/>aws-backup-weekly-review"]
  end

  BJ --> EB1 --> EB2
  WH --> INV
  S1 --> INV
  S2 --> INV
  INV -- "assumes (read-only)" --> RO
  INV --> OUT1["Summary card, Slack, email:<br/>cause, proof, blast radius, fix"]
  OUT1 -. "operator feedback<br/>(verdict + actual cause)" .-> REF
  REF -. "read in later investigations" .-> INV
  OUT1 -. "approve a fix" .-> ER

  WR --> S5
  WR --> S3
  WR --> S4
  S3 -- reads --> MEM
  WR -- "reads (never writes)" --> MEM
  WR --> OUT2["One artifact, recommendations,<br/>short notification"]
```

Solid arrows are the normal flow. Dotted arrows are optional or happen later.

## 2. Reactive flow: a failed job becomes a structured root cause

```mermaid
sequenceDiagram
  participant B as AWS Backup
  participant E as EventBridge + bridge Lambda
  participant A as Agent (investigation)
  participant K as failure-investigation skill
  participant C as CloudTrail / AWS APIs
  participant U as Operator (Slack, web app)

  B->>E: Job state change (FAILED, ABORTED, EXPIRED)
  E->>A: Webhook with job ID, account, status message
  A->>K: Load skill, classify the status message
  K-->>A: One of five investigation paths
  A->>C: Read-only calls named by that path (DescribeKey, ListBackupJobs, LookupEvents...)
  A->>A: Validate against the AWS Backup Developer Guide
  A->>U: Nine labeled lines: class, cause, proof, documented behavior, timeline, blast radius, exposure, fix, ruled out
  U-->>A: Optional feedback: verdict and actual cause
  A->>A: Daily learning task stores a reflection
```

The five investigation paths (one file each in `skills/aws-backup-failure-investigation/references/`):

| Path | Typical status message | Typical evidence |
|---|---|---|
| Job couldn't start or finish | Expired, aborted, overlapping job, vault or resource does not exist | Job and vault history, `DeleteBackupVault` or `DeleteVolume` in CloudTrail |
| Backup role | "not authorized to perform ..." naming the backup role | Attached role policies, `DetachRolePolicy` in CloudTrail |
| Encryption key | "KMS key is disabled", key access denied | `DescribeKey`, `DisableKey` in CloudTrail |
| Copy destination | Cross-organization copy, service-managed key, access denied on the destination vault | Destination vault policy, key, and organization |
| Vault Lock retention | "lifecycle is outside the valid range for backup vault" | Vault Lock min and max versus the plan lifecycle |

The skill never decides that a change was a test, and it always proposes a fix without applying it.

## 3. Proactive flow: the weekly review

```mermaid
flowchart TD
  T["Schedule, e.g. rate(7 days)<br/>or Run Now"] --> AG["aws-backup-weekly-review"]
  AG --> M{"backup-standards<br/>readable?"}
  M -- no --> N0["Notify, run coverage and cost only"]
  M -- yes --> SUB["Collect data for each connected account<br/>(sub-agents; wait for all)"]
  SUB --> CR["Coverage review<br/>(community skill)<br/>coverage states, plan quality, vault posture"]
  SUB --> SC["Standards compliance<br/>your tier numbers vs. what exists"]
  SUB --> CO["Cost optimization<br/>spend your standards don't require"]
  CR --> RPT
  SC --> RPT
  CO --> RPT
  RPT["One artifact:<br/>ratings, ranked gaps (tier-1 first), ranked costs, not-reviewed list"] --> REC["Recommendations<br/>critical coverage, tier-1 gaps, top cost items"]
  RPT --> NT["Notification: title + two sentences"]
```

How the three skills divide the work:

| Question | Skill | Where the thresholds come from |
|---|---|---|
| Is a resource protected at all, and is the backup current? | `aws-backup-coverage-review` (community) | Fixed defaults in the skill |
| Does the configuration meet **our** numbers per tier? | `aws-backup-standards-compliance` | `backup-standards` memory store |
| Are we paying for backup we don't require? | `aws-backup-cost-optimization` | `backup-standards` memory store (never recommends retention below the minimum) |

Changing a standard is a memory edit. For example, raising the tier-1 minimum retention from 35 to 60 days changes the next report with no skill edit (test T2 in `lab/TEST_PLAN.md`).

## 4. Learning loop (reflections)

1. Open an investigation in the web app and choose **Add feedback**.
2. Mark the root cause **incorrect** and enter the actual cause.
3. A daily learning task writes a reflection to the `reflections` store.
4. A later investigation of the same failure reads the reflection. No skill file changes (test T3).

## 5. Directed actions (optional)

After an investigation names a fix, you can ask the agent to run a mitigation plan. The agent proposes it, you approve each stage, and AWS acts with credentials scoped to that operation and resource. CloudTrail names the approving operator. The role allows only `kms:EnableKey` and `backup:UpdateBackupPlan` on resources tagged `DevOpsAgentManaged=true`, plus read-only checks. See [`../directed-actions/README.md`](../directed-actions/README.md).

## 6. Components, inputs, and outputs

| Component | Path | Reads | Writes | Agent type |
|---|---|---|---|---|
| Failure investigation skill | `skills/aws-backup-failure-investigation/` | Job, vault, key, role, CloudTrail | Investigation findings | `INCIDENT_RCA`, `CHAT` |
| Incident summary skill | `skills/aws-backup-incident-summary/` | Investigation findings | Card and Slack layout | `INCIDENT_UI` |
| Standards compliance skill | `skills/aws-backup-standards-compliance/` | Plans, vaults, copies, Vault Lock, keys, `backup-standards` | Findings in the review artifact | Generic (custom agent) |
| Cost optimization skill | `skills/aws-backup-cost-optimization/` | Recovery points, Cost Explorer, `backup-standards` | Findings in the review artifact | Generic (custom agent) |
| Weekly review agent | `custom-agents/aws-backup-weekly-review/` | The three skills, `backup-standards` | One artifact, recommendations, one notification | Custom agent |
| Standards memory | `standards-memory/` | n/a | Example content for the store | Memory store |
| Elevated role | `directed-actions/elevated-role.yaml` | n/a | Scoped fixes after approval | IAM role per account |
| Bridge Lambda | `docs/bridge-lambda/index.py` | EventBridge event | Webhook call | Part 1 |

## 7. Trust and permission boundaries

- **Investigation is read-only.** The agent assumes a role with the AWS-managed `AIDevOpsAgentAccessPolicy`. The skills' data-collection files list the calls they use.
- **Changes need approval and a separate role.** Only the optional elevated role can change anything, and only tagged keys and plans.
- **Custom stores are writable by the agent.** The weekly review prompt forbids writing to `backup-standards`. After each run, check that its memories are unchanged.
- **Custom agents need two settings the form hides.** Assign the `use_aws` tool, and set the review skills to the Generic agent type (see [`TROUBLESHOOTING.md`](TROUBLESHOOTING.md)).
- **Agent Spaces that take accounts from AWS Organizations can't make AWS changes**, so directed actions need accounts associated directly.

## 8. What you do by hand

| Step | Why it isn't scripted |
|---|---|
| Connect GitHub and import each skill | Browser-based authorization |
| Add the community `aws-backup-coverage-review` skill from the catalog | The CLI can't add catalog skills |
| Assign `use_aws` and the other tools to the custom agent | The form has no tools field |
| Turn on Agent Actions for the Agent Space | The lab CLI version has no `--preferences` option |
| Run Now or schedule the custom agent | There is no CLI for Run Now |
| Give investigation feedback | Done in the web app |
