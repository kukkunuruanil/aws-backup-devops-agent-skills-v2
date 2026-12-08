#!/bin/zsh
source "${LAB_ENV:-$HOME/.backup-lab.env}" 2>/dev/null || { echo "Missing ${LAB_ENV:-$HOME/.backup-lab.env}. Copy lab/lab.env.example there and fill it in."; exit 1; }
# Uploads the skills in ../../skills to the Agent Space as INACTIVE assets (zip upload, replaces all files of an existing skill).
# Creates a skill that doesn't exist yet. Deletes nothing. Output also saved to /tmp/deploy-skills.log
# A changed skill invalidates earlier runs: rerun every fault with and without it.
set -u
exec > >(tee -a /tmp/deploy-skills.log) 2>&1
export AWS_PROFILE=${AWS_PROFILE:-$LAB_PROFILE} AWS_REGION=${AWS_REGION:-$LAB_REGION}
SPACE=${SPACE:-$LAB_SPACE}
SK="${LAB_REPO:-$HOME/aws-backup-devops-agent-skills-v2}/skills"
[ "$(aws sts get-caller-identity --query Account --output text)" = "$LAB_ACCOUNT" ] || { echo "WRONG ACCOUNT - stopping"; exit 1; }
typeset -A TYPES
TYPES[aws-backup-failure-investigation]='["INCIDENT_RCA","CHAT"]'
TYPES[aws-backup-incident-summary]='["INCIDENT_UI"]'
# GENERIC: a custom agent mounted these skills only with GENERIC (lab runs T1-1 and T1-2).
TYPES[aws-backup-cost-optimization]='["GENERIC"]'
TYPES[aws-backup-standards-compliance]='["GENERIC"]'
for s in ${(k)TYPES}; do
  z=/tmp/deploy-$s.zip; rm -f $z; (cd $SK/$s && zip -q -r $z . -x "evals/*" -x "CHANGELOG.md" -x ".*")
  id=$(aws devops-agent list-assets --agent-space-id $SPACE --asset-type skill --query "items[?metadata.name=='$s'].assetId | [0]" --output text)
  if [ -n "$id" ] && [ "$id" != "None" ]; then
    printf '%s' "{\"agentSpaceId\":\"$SPACE\",\"assetId\":\"$id\",\"metadata\":{\"agent_types\":${TYPES[$s]},\"status\":\"INACTIVE\"},\"content\":{\"zip\":{\"zipFile\":\"$(base64 -i $z | tr -d '\n')\"}}}" > /tmp/deploy-$s.json
    echo "Updating $s ($id)"; aws devops-agent update-asset --cli-input-json file:///tmp/deploy-$s.json --query 'asset.{name:metadata.name,version:version,status:metadata.status}' --output text || exit 1
  else
    printf '%s' "{\"agentSpaceId\":\"$SPACE\",\"assetType\":\"skill\",\"metadata\":{\"agent_types\":${TYPES[$s]},\"status\":\"INACTIVE\"},\"content\":{\"zip\":{\"zipFile\":\"$(base64 -i $z | tr -d '\n')\"}}}" > /tmp/deploy-$s.json
    echo "Creating $s"; aws devops-agent create-asset --cli-input-json file:///tmp/deploy-$s.json --query 'asset.{id:assetId,name:metadata.name}' --output text || exit 1
  fi
done
aws devops-agent list-assets --agent-space-id $SPACE --asset-type skill --query 'items[].[assetId,metadata.name,metadata.status,join(`,`,metadata.agent_types),version]' --output text
