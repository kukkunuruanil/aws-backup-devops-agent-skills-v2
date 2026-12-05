# Data collection

All calls are read-only. Every IAM action is in the AWS managed `AIDevOpsAgentAccessPolicy` (`backup:Describe*`, `backup:List*`, `backup:GetBackupPlan`, `ce:Get*`, and `Describe*` for resource services).

| Step | API | Used for |
|---|---|---|
| 1 | `ce:GetCostAndUsage` (SERVICE = AWS Backup, group by USAGE_TYPE and LINKED_ACCOUNT, monthly) | Cost baseline |
| 2, 3, 4 | `backup:ListBackupPlans`, `backup:GetBackupPlan` | Rules, lifecycles, copy actions |
| 2, 4, 5 | `backup:ListBackupVaults`, `backup:DescribeBackupVault` | Vaults, Vault Lock settings, recovery point counts |
| 2, 4, 5 | `backup:ListRecoveryPointsByBackupVault` | Age, size, status, lifecycle, source |
| 5 | `backup:ListProtectedResources` and the resource service's `Describe*` | Orphaned recovery points |

| Error | What to do |
|---|---|
| `AccessDeniedException` | Record under Gaps and continue |
| Cost Explorer not readable | Report sizes only, and say so under Gaps |
