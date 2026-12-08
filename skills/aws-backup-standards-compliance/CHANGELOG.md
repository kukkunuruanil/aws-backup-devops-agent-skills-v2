# Changelog

## 1.0.1
- Writes a "Standards used" block with the exact values loaded from memory and uses only those values; the coverage review's fixed 35-day check must be labeled as its default. (Lab run T2-1: after the tier-1 minimum changed to 60 days, the final report cited 35.) Not yet retested.

## 1.0.0
- First version: standards loaded from the backup-standards memory store, checks for frequency, retention, copies, Vault Lock, keys, and freshness, ranked gaps with Well-Architected mapping, and an explicit boundary with aws-backup-coverage-review. Not yet tested.
