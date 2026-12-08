# Layout of the `backup-standards` memory store

The skill reads one memory per domain. The example content is in `standards-memory/` at the repository root. Write your own values, and keep the same memory names so the skill finds them.

| Memory name | What the skill reads from it |
|---|---|
| `standards/tiers` | The tag key that sets a resource's tier (example `backup-tier`), the tier names, the default for an untiered resource, the services in scope, and the exemption tag |
| `standards/coverage` | Which tiers must be in a plan, and the freshness rule (frequency plus one day) |
| `standards/retention` | Minimum frequency, minimum retention, and maximum retention for each tier |
| `standards/copies` | Required cross-Region and cross-account copies for each tier, approved Regions, the archive account and vault |
| `standards/vault-lock` | Required lock mode and retention range for each kind of vault |
| `standards/encryption` | Customer managed key requirement, rotation, key state, and copy destination key policy |

Rules for writing standards the skill can use:
- State each requirement as a number or a yes or no, per tier.
- Say which side owns the boundary: retention below the minimum is a gap for this skill, and retention above the maximum is a cost finding.
- Write the store description so the agent opens it for any backup review: "Backup standards for this organization: tier definitions, required frequency and retention, copy requirements, Vault Lock, and encryption. Read before any backup posture or cost review."
