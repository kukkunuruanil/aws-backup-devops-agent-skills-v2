#!/bin/zsh
source "${LAB_ENV:-$HOME/.backup-lab.env}" 2>/dev/null || { echo "Missing ${LAB_ENV:-$HOME/.backup-lab.env}. Copy lab/lab.env.example there and fill it in."; exit 1; }
# Fixes the two problems found in run T1-1:
#   1. The custom agent had no tools, so it could not call AWS APIs. Adds use_aws, lookup_cloudtrail_events and verify_aws_claim
#      (names from the run's tool manifest).
#   2. None of the three attached skills was mounted (only system skills were). Sets the three review skills to agent type GENERIC.
# Prints the before and after metadata. Output also saved to /tmp/lab2-fix-review-agent.log
set -u
exec > >(tee -a /tmp/lab2-fix-review-agent.log) 2>&1
export AWS_PROFILE=$LAB_PROFILE AWS_REGION=$LAB_REGION
SPACE=$LAB_SPACE
AGENT=$LAB_AGENT
[ "$(aws sts get-caller-identity --query Account --output text)" = "$LAB_ACCOUNT" ] || { echo "WRONG ACCOUNT - stopping"; exit 1; }
echo "== $(date -u +%FT%TZ) before"
aws devops-agent get-asset --agent-space-id $SPACE --asset-id $AGENT --query 'asset.metadata' --output json
echo "== adding tools to the agent"
aws devops-agent update-asset --agent-space-id $SPACE --asset-id $AGENT \
  --metadata '{"tools":["use_aws","lookup_cloudtrail_events","verify_aws_claim"]}' \
  --query 'asset.metadata.{tools:tools,skills:skills,stores:memory_stores}' --output json || { echo "TOOLS UPDATE FAILED. Send Kiro the error text."; exit 1; }
echo "== setting the review skills to GENERIC"
for id in $LAB_COVERAGE_SKILL $LAB_STANDARDS_SKILL $LAB_COST_SKILL; do
  aws devops-agent update-asset --agent-space-id $SPACE --asset-id $id --metadata '{"agent_types":["GENERIC"]}' \
    --query 'asset.metadata.{name:name,types:agent_types,status:status}' --output text || { echo "SKILL UPDATE FAILED for $id"; exit 1; }
done
echo "Done. Next: start  zsh /tmp/lab2-wait-review-run.sh T1-2  and then choose Run Now in the web app."
