#!/bin/zsh
source "${LAB_ENV:-$HOME/.backup-lab.env}" 2>/dev/null || { echo "Missing ${LAB_ENV:-$HOME/.backup-lab.env}. Copy lab/lab.env.example there and fill it in."; exit 1; }
# Uploads the updated standards compliance skill (keeps GENERIC, ACTIVE) and the updated system prompt of the weekly review agent.
# Output also saved to /tmp/lab2-update-review.log
set -u
exec > >(tee -a /tmp/lab2-update-review.log) 2>&1
export AWS_PROFILE=$LAB_PROFILE AWS_REGION=$LAB_REGION
SPACE=$LAB_SPACE
ROOT="${LAB_REPO:-$HOME/aws-backup-devops-agent-skills-v2}"
SKILL_ID=$LAB_STANDARDS_SKILL
AGENT=$LAB_AGENT
[ "$(aws sts get-caller-identity --query Account --output text)" = "$LAB_ACCOUNT" ] || { echo "WRONG ACCOUNT - stopping"; exit 1; }
z=/tmp/standards-skill.zip; rm -f $z; (cd "$ROOT/skills/aws-backup-standards-compliance" && zip -q -r $z . -x "evals/*" -x "CHANGELOG.md" -x ".*")
printf '%s' "{\"agentSpaceId\":\"$SPACE\",\"assetId\":\"$SKILL_ID\",\"metadata\":{\"agent_types\":[\"GENERIC\"],\"status\":\"ACTIVE\"},\"content\":{\"zip\":{\"zipFile\":\"$(base64 -i $z | tr -d '\n')\"}}}" > /tmp/standards-skill.json
aws devops-agent update-asset --cli-input-json file:///tmp/standards-skill.json --query 'asset.{name:metadata.name,version:version,status:metadata.status,types:metadata.agent_types}' --output text || { echo "SKILL UPDATE FAILED"; exit 1; }
python3 - "$SPACE" "$AGENT" "$ROOT/custom-agents/aws-backup-weekly-review/SYSTEM_PROMPT.md" > /tmp/agent-prompt.json <<'PY'
import json,sys
space,agent,path=sys.argv[1:4]
text="Scope for this test: review only account "+__import__("os").environ["LAB_ACCOUNT"]+" in "+__import__("os").environ["LAB_REGION"]+".\n\n"+open(path).read()
print(json.dumps({"agentSpaceId":space,"assetId":agent,"content":{"file":{"path":"AGENT.md","body":{"text":text}}}}))
PY
aws devops-agent update-asset --cli-input-json file:///tmp/agent-prompt.json --query 'asset.{name:metadata.name,version:version,tools:metadata.tools}' --output json || { echo "PROMPT UPDATE FAILED"; exit 1; }
echo "Updated. Next: zsh /tmp/lab2-wait-review-run.sh T2-2, then Run Now."
