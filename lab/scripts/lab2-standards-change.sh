#!/bin/zsh
source "${LAB_ENV:-$HOME/.backup-lab.env}" 2>/dev/null || { echo "Missing ${LAB_ENV:-$HOME/.backup-lab.env}. Copy lab/lab.env.example there and fill it in."; exit 1; }
# T2: changes the tier-1 minimum retention in the standards/retention memory from 35 to 60 days (or back).
#   zsh /tmp/lab2-standards-change.sh set60 | restore35 | show        Output also saved to /tmp/lab2-standards-change.log
set -u
exec > >(tee -a /tmp/lab2-standards-change.log) 2>&1
export AWS_PROFILE=$LAB_PROFILE AWS_REGION=$LAB_REGION
SPACE=$LAB_SPACE
MEM=$LAB_RETENTION_MEMORY
SRC="${LAB_REPO:-$HOME/aws-backup-devops-agent-skills-v2}/standards-memory/retention.md"
[ "$(aws sts get-caller-identity --query Account --output text)" = "$LAB_ACCOUNT" ] || { echo "WRONG ACCOUNT - stopping"; exit 1; }
echo "== $(date -u +%FT%TZ) ${1:-show}"
case ${1:?set60, restore35 or show} in
  set60)     python3 -c 'import sys;s=open(sys.argv[1]).read();a="| tier-1 | Daily | 35 days | 365 days |";assert a in s;print(s.replace(a,"| tier-1 | Daily | 60 days | 365 days |"),end="")' "$SRC" > /tmp/retention-new.md || exit 1 ;;
  restore35) cp "$SRC" /tmp/retention-new.md ;;
  show)      aws devops-agent get-asset --agent-space-id $SPACE --asset-id $MEM --query 'asset.{name:metadata.name,version:version,updated:updatedAt}' --output text
             aws devops-agent get-asset-content --agent-space-id $SPACE --asset-id $MEM --output text 2>/dev/null | grep "tier-1" | head -2; exit 0 ;;
  *) echo "Use set60, restore35 or show"; exit 1 ;;
esac
python3 - "$SPACE" "$MEM" /tmp/retention-new.md > /tmp/retention-update.json <<'PY'
import json,sys
print(json.dumps({"agentSpaceId":sys.argv[1],"assetId":sys.argv[2],"content":{"file":{"path":"retention.md","body":{"text":open(sys.argv[3]).read()}}}}))
PY
aws devops-agent update-asset --cli-input-json file:///tmp/retention-update.json --query 'asset.{name:metadata.name,version:version}' --output text || { echo "UPDATE FAILED. Send Kiro the error text."; exit 1; }
grep "tier-1" /tmp/retention-new.md | head -1
