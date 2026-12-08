# Directed actions: elevated role for AWS Backup fixes

> **Sample code.** This is sample code. It is not intended for production use without additional review and testing. Validate it in a non-production environment first, and review its IAM permissions against your organization's policies.

`elevated-role.yaml` is a CloudFormation template for the customer managed role that lets AWS Ops Agent carry out an approved AWS Backup fix. Its permission policy is a ceiling. The agent never acts at the ceiling: each approved operation gets credentials scoped to that operation and resource, and every approval is attributed to the approving operator in AWS CloudTrail.

The policy allows only:

| Action | Scope | Fixes |
|---|---|---|
| `kms:EnableKey` | Keys tagged `DevOpsAgentManaged=true` | A disabled vault key |
| `backup:UpdateBackupPlan` | Plans tagged `DevOpsAgentManaged=true` | A plan lifecycle outside a Vault Lock range, or a window too short |
| `backup:Describe*`, `Get*`, `List*`, `kms:DescribeKey`, `kms:GetKeyPolicy` | All | Checks before and after a change |

What stays with a person: deleting resources, starting backup or copy jobs (they pass a role), and IAM or key policy edits. The agent refuses delete operations and, by default, operations that pass an IAM role. If an Agent Space gets its accounts from AWS Organizations, the agent can't make AWS changes at all.

## Before you use it

1. In the console, open **Configuration**, then **Agent Actions**, then **View Supported Actions**, and remove any action in the template that isn't listed.
2. Turn on **Agent Actions** for the Agent Space in the console. The installed AWS CLI (2.35.11 in the lab) has no `--preferences` option on `update-agent-space`, although the documentation shows one. Use the console, or a newer CLI.
3. Deploy the template in each account, in the Agent Space Region, and register the role ARN on the account's association in the console. Wait until its status is `valid`.
4. Tag only the keys and plans the agent may change with `DevOpsAgentManaged=true`.
5. Test in a test account first (`lab/TEST_PLAN.md`, test T4). The `aws:ResourceTag` conditions for both actions are not yet confirmed.
