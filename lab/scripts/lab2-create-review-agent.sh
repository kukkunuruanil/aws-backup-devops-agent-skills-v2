#!/bin/zsh
source "${LAB_ENV:-$HOME/.backup-lab.env}" 2>/dev/null || { echo "Missing ${LAB_ENV:-$HOME/.backup-lab.env}. Copy lab/lab.env.example there and fill it in."; exit 1; }
# Creates the aws-backup-weekly-review custom agent through the API (the same configuration the web app form stores).
# It attaches the three review skills and the backup-standards store, and prepends a test scope line to the system prompt.
# After it succeeds, open the agent in the web app (Agents, Custom Agents) and choose Run Now.
# Output also saved to /tmp/lab2-create-review-agent.log
set -u
exec > >(tee -a /tmp/lab2-create-review-agent.log) 2>&1
export AWS_PROFILE=$LAB_PROFILE AWS_REGION=$LAB_REGION
SPACE=$LAB_SPACE
PROMPT=${PROMPT:-"${0:A:h}/../../custom-agents/aws-backup-weekly-review/SYSTEM_PROMPT.md"}
[ -s "$PROMPT" ] || PROMPT="${LAB_REPO:-$HOME/aws-backup-devops-agent-skills-v2}/custom-agents/aws-backup-weekly-review/SYSTEM_PROMPT.md"
[ -s "$PROMPT" ] || { echo "System prompt not found"; exit 1; }
[ "$(aws sts get-caller-identity --query Account --output text)" = "$LAB_ACCOUNT" ] || { echo "WRONG ACCOUNT - stopping"; exit 1; }
existing=$(aws devops-agent list-assets --agent-space-id $SPACE --asset-type custom_agent --query "items[?metadata.name=='aws-backup-weekly-review'].assetId | [0]" --output text)
[ -n "$existing" ] && [ "$existing" != "None" ] && { echo "Agent already exists ($existing). Open it in the web app and choose Run Now."; exit 0; }
python3 - "$SPACE" "$PROMPT" > /tmp/create-review-agent.json <<'PY'
import json,sys
space,path=sys.argv[1:3]
text="Scope for this test: review only account "+__import__("os").environ["LAB_ACCOUNT"]+" in "+__import__("os").environ["LAB_REGION"]+".\n\n"+open(path).read()
print(json.dumps({"agentSpaceId":space,"assetType":"custom_agent",
 "metadata":{"name":"aws-backup-weekly-review",
   "skills":[__import__("os").environ["LAB_COVERAGE_SKILL"],__import__("os").environ["LAB_STANDARDS_SKILL"],__import__("os").environ["LAB_COST_SKILL"]],
   "memory_stores":[__import__("os").environ["LAB_STANDARDS_STORE"]]},
 "content":{"file":{"path":"AGENT.md","body":{"text":text}}}}))
PY
aws devops-agent create-asset --cli-input-json file:///tmp/create-review-agent.json --query 'asset.{id:assetId,name:metadata.name,skills:metadata.skills,stores:metadata.memory_stores}' --output json || { echo "CREATE FAILED. Send Kiro the error text."; exit 1; }
echo "Created. Next: web app, Agents, Custom Agents, aws-backup-weekly-review, Run Now."
