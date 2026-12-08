#!/bin/zsh
source "${LAB_ENV:-$HOME/.backup-lab.env}" 2>/dev/null || { echo "Missing ${LAB_ENV:-$HOME/.backup-lab.env}. Copy lab/lab.env.example there and fill it in."; exit 1; }
# Read-only. Finds the newest weekly-review custom agent run, exports its task, executions and journal, and the recommendations.
#   zsh /tmp/lab2-export-review-run.sh [label, default T1-1]      Output also saved to /tmp/lab2-export-review-run.log
set -u
exec > >(tee -a /tmp/lab2-export-review-run.log) 2>&1
export AWS_PROFILE=$LAB_PROFILE AWS_REGION=$LAB_REGION
SPACE=$LAB_SPACE
L=${1:-T1-1}; D=/tmp/opsagent-export-run/$L; mkdir -p $D
aws devops-agent list-backlog-tasks --agent-space-id $SPACE --output json > $D/all-tasks.json || exit 1
TID=$(python3 - $D/all-tasks.json <<'PY'
import json,sys
ts=json.load(open(sys.argv[1]))["tasks"]
c=[t for t in ts if "weekly" in (t.get("title","")+t.get("description","")).lower() or "aws-backup-weekly-review" in json.dumps(t)]
c.sort(key=lambda t:t["createdAt"],reverse=True)
if c: print(c[0]["taskId"])
else:
    sys.stderr.write("No task mentions the weekly review. Newest 8 tasks:\n")
    for t in sorted(ts,key=lambda t:t["createdAt"],reverse=True)[:8]: sys.stderr.write("  %s %s %s %s\n"%(t["createdAt"][:19],t["taskId"][:8],t.get("taskType"),t["title"][:70]))
PY
)
[ -n "$TID" ] || { echo "Send Kiro the list above."; exit 1; }
echo "Review run task: $TID"
zsh /tmp/opsagent-export-task.sh $TID $L
aws devops-agent list-recommendations --agent-space-id $SPACE --output json > $D/recommendations.json 2>$D/recommendations.err && echo "Recommendations exported ($(python3 -c "import json;d=json.load(open('$D/recommendations.json'));print(len(next(iter(d.values()))) if d else 0)" 2>/dev/null))" || { echo "list-recommendations failed:"; head -2 $D/recommendations.err; }
echo "Exported to $D"
