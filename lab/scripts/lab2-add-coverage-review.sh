#!/bin/zsh
source "${LAB_ENV:-$HOME/.backup-lab.env}" 2>/dev/null || { echo "Missing ${LAB_ENV:-$HOME/.backup-lab.env}. Copy lab/lab.env.example there and fill it in."; exit 1; }
# Uploads the community aws-backup-coverage-review skill (unmodified zip, upstream version 1.0.3) as a user skill, then activates the review skills.
# Output also saved to /tmp/lab2-add-coverage-review.log
set -u
exec > >(tee -a /tmp/lab2-add-coverage-review.log) 2>&1
export AWS_PROFILE=$LAB_PROFILE AWS_REGION=$LAB_REGION
SPACE=$LAB_SPACE
Z=/tmp/aws-backup-coverage-review.zip
[ "$(aws sts get-caller-identity --query Account --output text)" = "$LAB_ACCOUNT" ] || { echo "WRONG ACCOUNT - stopping"; exit 1; }
[ -s $Z ] || { echo "Missing $Z"; exit 1; }
id=$(aws devops-agent list-assets --agent-space-id $SPACE --asset-type skill --query "items[?metadata.name=='aws-backup-coverage-review'].assetId | [0]" --output text)
if [ -n "$id" ] && [ "$id" != "None" ]; then echo "Already present ($id) - not uploading again"
else
  printf '%s' "{\"agentSpaceId\":\"$SPACE\",\"assetType\":\"skill\",\"metadata\":{\"agent_types\":[\"CHAT\"],\"status\":\"INACTIVE\"},\"content\":{\"zip\":{\"zipFile\":\"$(base64 -i $Z | tr -d '\n')\"}}}" > /tmp/add-coverage-review.json
  aws devops-agent create-asset --cli-input-json file:///tmp/add-coverage-review.json --query 'asset.{id:assetId,name:metadata.name,status:metadata.status,types:metadata.agent_types}' --output json || { echo "UPLOAD FAILED. Send Kiro the error text."; exit 1; }
fi
zsh /tmp/lab2-review-skills.sh activate
