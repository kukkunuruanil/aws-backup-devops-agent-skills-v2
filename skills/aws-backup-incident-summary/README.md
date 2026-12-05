# AWS Backup Incident Summary

Sets the investigation summary card, the Slack card, and its replies for AWS Backup failure investigations, so backup administrators see the failed job, the data at risk, the cause, the proof, the blast radius, and the fix, in that order.

> **Sample code.** This skill is provided as sample code. It is not intended for production use without additional review and testing. Validate it in a non-production environment first, and review its IAM permissions against your organization's policies.

## How to Use This Skill

Add it with the agent type Incident UI (`INCIDENT_UI`). The Incident UI agent writes the summary card and replies, and sections you add also appear in the investigation summary in the web app. Use it with `aws-backup-failure-investigation`, which produces the content.
