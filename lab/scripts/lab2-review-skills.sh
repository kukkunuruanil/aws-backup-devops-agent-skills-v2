#!/bin/zsh
source "${LAB_ENV:-$HOME/.backup-lab.env}" 2>/dev/null || { echo "Missing ${LAB_ENV:-$HOME/.backup-lab.env}. Copy lab/lab.env.example there and fill it in."; exit 1; }
# Activates or deactivates the three weekly-review skills (coverage review, standards compliance, cost optimization).
# Never touches the failure skill or the incident summary skill.   zsh /tmp/lab2-review-skills.sh activate | deactivate | status
# Output also saved to /tmp/lab2-review-skills.log
set -u
exec > >(tee -a /tmp/lab2-review-skills.log) 2>&1
export AWS_PROFILE=$LAB_PROFILE AWS_REGION=$LAB_REGION
SPACE=$LAB_SPACE
[ "$(aws sts get-caller-identity --query Account --output text)" = "$LAB_ACCOUNT" ] || { echo "WRONG ACCOUNT - stopping"; exit 1; }
ACTION=${1:?activate, deactivate or status}
case $ACTION in activate) ST=ACTIVE;; deactivate) ST=INACTIVE;; status) ST="";; *) echo "Use activate, deactivate or status"; exit 1;; esac
echo "== $(date -u +%FT%TZ) $ACTION"
for name in aws-backup-coverage-review aws-backup-standards-compliance aws-backup-cost-optimization; do
  id=$(aws devops-agent list-assets --agent-space-id $SPACE --asset-type skill --query "items[?metadata.name=='$name'].assetId | [0]" --output text)
  if [ -z "$id" ] || [ "$id" = "None" ]; then
    echo "MISSING: $name"
    [ "$name" = "aws-backup-coverage-review" ] && echo "  Add it in the web app: Knowledge, Skills, Browse catalog, search 'aws-backup-coverage-review', Add to agent space. Then run this script again."
    continue
  fi
  [ -n "$ST" ] && aws devops-agent update-asset --agent-space-id $SPACE --asset-id $id --metadata "{\"status\":\"$ST\"}" >/dev/null
done
aws devops-agent list-assets --agent-space-id $SPACE --asset-type skill --query 'items[].[metadata.name,metadata.status,join(`,`,metadata.agent_types),version]' --output text | grep -E "backup" 
