# Backup standards memory store

These files are the content of the custom memory store `backup-standards`. A memory store holds facts the agent reads when they apply. The `aws-backup-standards-compliance` skill and the weekly review read it so the standard can change without editing a skill.

Create the store, then one memory per file. Memory names are `/`-separated lowercase kebab-case paths, so the folders below are the name prefixes. Write each description so the agent can decide from it alone whether to open the memory.

## Create the store

Run `lab/scripts/create-standards-memory.sh` (see `lab/README.md` for setup). It creates the `backup-standards` store and one memory per file below, and skips anything that already exists. You can also create the store and memories in the console, or ask Chat: "In the backup-standards store, remember that tier 1 resources need daily backups kept for at least 35 days."

The store description matters, because the agent reads it to decide whether to open the store: "Backup standards for this organization: tier definitions, required backup frequency and retention, cross-Region and cross-account copy requirements, Vault Lock mode and retention range, and encryption requirements. Read before any backup posture or cost review."

## Files
| Memory name | File |
|---|---|
| `standards/tiers` | `tiers.md` |
| `standards/coverage` | `coverage.md` |
| `standards/retention` | `retention.md` |
| `standards/copies` | `copies.md` |
| `standards/vault-lock` | `vault-lock.md` |
| `standards/encryption` | `encryption.md` |

The values are examples. Replace them with your own standards before use.
