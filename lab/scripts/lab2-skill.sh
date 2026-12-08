#!/bin/zsh
source "${LAB_ENV:-$HOME/.backup-lab.env}" 2>/dev/null || { echo "Missing ${LAB_ENV:-$HOME/.backup-lab.env}. Copy lab/lab.env.example there and fill it in."; exit 1; }
# Switches the AWS Backup failure skill and the incident summary skill on or off. Nothing else changes.
#   zsh /tmp/lab2-skill.sh activate | deactivate | status
set -u
exec > >(tee -a /tmp/lab2-skill.log) 2>&1
export AWS_PROFILE=$LAB_PROFILE AWS_REGION=$LAB_REGION
SPACE=$LAB_SPACE
FAIL_ID=$LAB_FAIL_SKILL
SUMMARY_ID=$LAB_SUMMARY_SKILL
[ "$(aws sts get-caller-identity --query Account --output text)" = "$LAB_ACCOUNT" ] || { echo "WRONG ACCOUNT - stopping"; exit 1; }
set_status() { aws devops-agent update-asset --agent-space-id $SPACE --asset-id $1 --metadata "{\"status\":\"$2\"}" --query 'asset.{name:metadata.name,status:metadata.status,types:metadata.agent_types}' --output json; }
case ${1:?activate, deactivate or status} in
  activate)   echo "== $(date -u +%FT%TZ) activate"; set_status $FAIL_ID ACTIVE; set_status $SUMMARY_ID ACTIVE ;;
  deactivate) echo "== $(date -u +%FT%TZ) deactivate"; set_status $FAIL_ID INACTIVE; set_status $SUMMARY_ID INACTIVE ;;
  status) ;;
  *) echo "Use activate, deactivate or status"; exit 1 ;;
esac
aws devops-agent list-assets --agent-space-id $SPACE --asset-type skill --query 'items[].[metadata.name,metadata.status,join(`,`,metadata.agent_types),version]' --output text
