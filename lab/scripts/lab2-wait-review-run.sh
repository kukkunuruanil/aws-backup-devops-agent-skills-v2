#!/bin/zsh
source "${LAB_ENV:-$HOME/.backup-lab.env}" 2>/dev/null || { echo "Missing ${LAB_ENV:-$HOME/.backup-lab.env}. Copy lab/lab.env.example there and fill it in."; exit 1; }
# Start this FIRST, then choose Run Now on the aws-backup-weekly-review agent in the web app.
# It waits for the run to appear, waits until it has finished and been quiet for 3 minutes, then exports it.
#   zsh /tmp/lab2-wait-review-run.sh [label, default T1-1]       Output also saved to /tmp/lab2-wait-review-run.log
set -u
exec > >(tee -a /tmp/lab2-wait-review-run.log) 2>&1
export AWS_PROFILE=$LAB_PROFILE AWS_REGION=$LAB_REGION
SPACE=$LAB_SPACE
L=${1:-T1-1}
START=$(date -u +%Y-%m-%dT%H:%M:%S)
echo "== $(date -u +%FT%TZ) waiting for a custom agent run created after $START. Now choose Run Now in the web app."
found=""
for i in {1..120}; do
  line=$(aws devops-agent list-backlog-tasks --agent-space-id $SPACE --output json | python3 -c '
import json,sys
from datetime import datetime, timezone
start=datetime.fromisoformat(sys.argv[1]+"+00:00"); best=None
skip=("Memory Dreaming","Extract Monitor","Assess Memory","Build Knowledge Graph","Create Agent Space","Create Tool Use")
for t in json.load(sys.stdin)["tasks"]:
    c=datetime.fromisoformat(t["createdAt"])
    if c<start or t.get("taskType")=="INVESTIGATION" or any(s in t["title"] for s in skip): continue
    if best is None or c>best[0]: best=(c,t)
if best:
    t=best[1]; u=datetime.fromisoformat(t["updatedAt"]); print(t["taskId"],t["status"],int((datetime.now(timezone.utc)-u).total_seconds()),t.get("taskType"),t["title"][:60].replace(" ","_"))
' $START)
  if [ -n "$line" ]; then
    set -- ${=line}; tid=$1; st=$2; age=$3
    echo "$(date -u +%TZ) task ${tid[1,8]} $4 status=$st quiet ${age}s"
    [ "$st" = "COMPLETED" ] && [ $age -ge 180 ] && { found=$tid; break; }
  else echo "$(date -u +%TZ) no run yet"; fi
  sleep 30
done
[ -n "$found" ] || { echo "Timed out. Run: zsh /tmp/lab2-check-agent.sh and send Kiro the output."; exit 1; }
echo "Run $found finished. Exporting."
zsh /tmp/opsagent-export-task.sh $found $L
D=/tmp/opsagent-export-run/$L
aws devops-agent list-recommendations --agent-space-id $SPACE --output json > $D/recommendations.json 2>$D/recommendations.err && echo "Recommendations exported" || { echo "list-recommendations failed:"; head -2 $D/recommendations.err; }
aws devops-agent list-assets --agent-space-id $SPACE --asset-type memory --output json > $D/memories-after.json
echo "Done. Tell Kiro: done $L"
