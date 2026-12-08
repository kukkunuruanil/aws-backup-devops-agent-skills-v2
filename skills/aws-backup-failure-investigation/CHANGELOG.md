# Changelog

## 1.0.1
- Routing: an explicit row sends "Backup job was stopped by user." to Job couldn't start or finish. A stopped job is never Unclassified (a skill-active lab run labeled it "Unclassified (manual stop)").
- The six failure class labels must be used exactly (lab runs wrote "Permissions (IAM role)" and "Vault Lock retention range").
- The root cause finding is nine lines that start with their exact labels, and "Documented behavior:" must end with the Developer Guide page title and URL (no lab run cited a page).
- Redacted managed policy names are inferred from AWSBackupDefaultServiceRole and labeled as inferred.
- Added the observed EFS "is not authorized to perform: elasticfilesystem:DescribeTags" message (already in failure-signatures.md and the routing table).
- NOT YET TESTED. Rerun every fault with and without the skill before publishing.

## 1.0.0
- First version: five failure classes, each with its own path file in references/ and a descriptive name used as the failure class label, a one-screen overview in SKILL.md, a fixed check order, a nine-part root cause (failure class, cause, proof, documented behavior, timeline, blast radius, exposure, fix, ruled out), a validation step against the AWS Backup Developer Guide (references/aws-backup-docs.md) with a Documented behavior part in the root cause, and evals for each class plus two negative cases.

## Review checklist for each change
- Path names match in SKILL.md, the path file title, the reference tables, the root cause label, and evals.
- Every new statement about AWS Backup behavior has a row in references/aws-backup-docs.md.
- metadata.version is raised once per pull request, with an entry here.
