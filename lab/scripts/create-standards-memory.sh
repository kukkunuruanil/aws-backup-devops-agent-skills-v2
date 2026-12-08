#!/bin/zsh
source "${LAB_ENV:-$HOME/.backup-lab.env}" 2>/dev/null || { echo "Missing ${LAB_ENV:-$HOME/.backup-lab.env}. Copy lab/lab.env.example there and fill it in."; exit 1; }
# Creates the backup-standards memory store and one memory per file in standards-memory/. Skips what exists.
# Usage: zsh create-standards-memory.sh        Output also saved to /tmp/create-standards-memory.log
set -u
exec > >(tee -a /tmp/create-standards-memory.log) 2>&1
export AWS_PROFILE=${AWS_PROFILE:-$LAB_PROFILE} AWS_REGION=${AWS_REGION:-$LAB_REGION}
SPACE=${SPACE:-$LAB_SPACE}
DIR="${LAB_REPO:-$HOME/aws-backup-devops-agent-skills-v2}/standards-memory"
[ "$(aws sts get-caller-identity --query Account --output text)" = "$LAB_ACCOUNT" ] || { echo "WRONG ACCOUNT - stopping"; exit 1; }
DESC="Backup standards for this organization: tier definitions, required backup frequency and retention, cross-Region and cross-account copy requirements, Vault Lock mode and retention range, and encryption requirements. Read before any backup posture or cost review."

STORE=$(aws devops-agent list-assets --agent-space-id $SPACE --asset-type memory_store --query "items[?metadata.name=='backup-standards'].assetId | [0]" --output text)
if [ -z "$STORE" ] || [ "$STORE" = "None" ]; then
  python3 - "$SPACE" "$DESC" > /tmp/mem-store.json <<'PY'
import json,sys
print(json.dumps({"agentSpaceId":sys.argv[1],"assetType":"memory_store",
 "metadata":{"name":"backup-standards","description":sys.argv[2],"agent_types":["GENERIC"]},
 "content":{"file":{"path":"README.md","body":{"text":"Backup standards. One memory per domain."}}}}))
PY
  STORE=$(aws devops-agent create-asset --cli-input-json file:///tmp/mem-store.json --query asset.assetId --output text) || { echo "Store creation failed"; exit 1; }
  echo "Created store $STORE"
else
  echo "Store exists: $STORE"
fi

typeset -A DESCS
DESCS[tiers]="Backup tiers: the tag that sets a resource's tier, tier meanings, default for untiered resources, and what is in scope."
DESCS[coverage]="Coverage standard: which tiers must be in an active backup plan and how fresh a recovery point must be."
DESCS[retention]="Required backup frequency and minimum and maximum retention for each tier."
DESCS[copies]="Required cross-Region and cross-account copies for each tier, approved Regions, and the archive account and vault."
DESCS[vault-lock]="Required Vault Lock mode and retention range for each kind of vault."
DESCS[encryption]="Encryption standard: customer managed key requirement, rotation, key state, and copy destination key policy."

existing=$(aws devops-agent list-assets --agent-space-id $SPACE --asset-type memory --query 'items[].metadata.name' --output text)
for f in tiers coverage retention copies vault-lock encryption; do
  if echo "$existing" | grep -qw "standards/$f"; then echo "Memory standards/$f exists - skipping"; continue; fi
  python3 - "$SPACE" "$STORE" "$f" "${DESCS[$f]}" "$DIR/$f.md" > /tmp/mem-$f.json <<'PY'
import json,sys
space,store,name,desc,path=sys.argv[1:6]
print(json.dumps({"agentSpaceId":space,"assetType":"memory",
 "metadata":{"name":"standards/"+name,"description":desc,"memory_store_id":store},
 "content":{"file":{"path":name+".md","body":{"text":open(path).read()}}}}))
PY
  aws devops-agent create-asset --cli-input-json file:///tmp/mem-$f.json --query 'asset.{id:assetId,name:metadata.name}' --output text || echo "FAILED: standards/$f"
done
echo "Memories now:"; aws devops-agent list-assets --agent-space-id $SPACE --asset-type memory --query 'items[].metadata.name' --output text
