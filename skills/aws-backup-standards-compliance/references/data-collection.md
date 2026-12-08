# Data collection

All calls are read-only and are in the AWS managed `AIDevOpsAgentAccessPolicy` (`backup:Describe*`, `backup:Get*`, `backup:List*`, `kms:DescribeKey`, `kms:GetKeyRotationStatus`, `tag:GetResources`, `organizations:Describe*`, `organizations:List*`).

| Step | API | Used for |
|---|---|---|
| 1 | Memory store `backup-standards` | The standards |
| 2 | `backup:ListBackupVaults` per Region | Regions in use |
| 3 | `tag:GetResources` (tag key from the tiers memory) | Tier of each resource |
| 3 | `organizations:ListPoliciesForTarget`, `organizations:DescribePolicy` | SCP that denies `tag:GetResources` |
| 4 | `backup:ListBackupPlans`, `backup:GetBackupPlan` | Rules, schedules, lifecycles, copy actions |
| 4 | `backup:ListBackupSelections`, `backup:GetBackupSelection` | Which resources a plan protects |
| 5 | `backup:DescribeBackupVault` | Lock fields, key ARN |
| 5 | `kms:DescribeKey`, `kms:GetKeyRotationStatus` | Key type, state, rotation |
| 6 | `backup:ListRecoveryPointsByResource` (`ManagedByAWSBackupOnly=true`) | Newest recovery point |

| Error | What to do |
|---|---|
| `AccessDeniedException` | Record the API and account under Not reviewed, and continue |
| Throttling | Retry once with a smaller scope, then record it |
| Memory store empty | Stop and say so |
