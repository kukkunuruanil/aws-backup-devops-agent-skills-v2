#!/bin/zsh
source "${LAB_ENV:-$HOME/.backup-lab.env}" 2>/dev/null || { echo "Missing ${LAB_ENV:-$HOME/.backup-lab.env}. Copy lab/lab.env.example there and fill it in."; exit 1; }
# Waits until the investigation for a run has concluded and stayed quiet, then reverts the fault and exports its journal.
#   zsh /tmp/lab2-wait-and-revert.sh <fault> <run-id> <webhook-time-UTC HH:MM:SS> [YYYY-MM-DD]
#   e.g. zsh /tmp/lab2-wait-and-revert.sh key-disabled KD-B1 21:15:03 2026-12-07
# Never reverts while the investigation is still running or was updated in the last 5 minutes.
# Output is also saved to /tmp/lab2-wait.log for Kiro to read.
set -u
exec > >(tee -a /tmp/lab2-wait.log) 2>&1
export AWS_PROFILE=$LAB_PROFILE AWS_REGION=$LAB_REGION
SPACE=$LAB_SPACE
FAULT=${1:?fault}; RUN=${2:?run id}; HOOK=${3:?webhook time HH:MM:SS}; DAY=${4:-$(date -u +%F)}
OUT=/tmp/opsagent-export-run; mkdir -p $OUT
echo; echo "===== $(date -u +%FT%TZ) wait-and-revert $FAULT $RUN (webhook $DAY $HOOK)"
[ "$(aws sts get-caller-identity --query Account --output text)" = "$LAB_ACCOUNT" ] || { echo "WRONG ACCOUNT - stopping"; exit 1; }

find_task() {
  aws devops-agent list-backlog-tasks --agent-space-id $SPACE --output json | python3 -c '
import json, sys
from datetime import datetime
hook = datetime.fromisoformat(sys.argv[1] + "T" + sys.argv[2] + "+00:00")
tasks = {t["taskId"]: t for t in json.load(sys.stdin)["tasks"]}
cands = []
for t in tasks.values():
    if __import__("os").environ["LAB_ACCOUNT"] not in t.get("description", "") or t.get("taskType") != "INVESTIGATION": continue
    c = datetime.fromisoformat(t["createdAt"])
    if abs((c - hook).total_seconds()) <= 120: cands.append((c, t))
if not cands: sys.exit()
cands.sort(key=lambda x: x[0])
t = cands[0][1]                      # the earliest task for this failure is the primary
own = "own"
if t.get("primaryTaskId") and t["primaryTaskId"] in tasks:
    p = tasks[t["primaryTaskId"]]    # linked: follow the primary
    pc = datetime.fromisoformat(p["createdAt"])
    own = "own" if abs((pc - hook).total_seconds()) <= 120 else "foreign"
    t = p
print(t["taskId"], t["status"], t["updatedAt"], own)
' $DAY $HOOK
}

task=""; foreign=""; for i in {1..90}; do
  line=$(find_task)
  if [ -n "$line" ]; then
    set -- ${=line}; tid=$1; st=$2; upd=$3; own=$4
    age=$(python3 -c 'import sys; from datetime import datetime, timezone; print(int((datetime.now(timezone.utc)-datetime.fromisoformat(sys.argv[1])).total_seconds()))' $upd)
    [ "$own" = "foreign" ] && foreign=1
    echo "$(date -u +%TZ) task $tid status=$st last update ${age}s ago ($own)"
    [ "$foreign" = "1" ] && echo "  This incident was linked to an investigation that another run started. Following it, but the run will be marked void."
    if [ "$st" = "COMPLETED" ] && [ $age -ge 300 ]; then task=$tid; break; fi
  else
    echo "$(date -u +%TZ) no investigation yet for that webhook"
  fi
  sleep 60
done
[ -n "$task" ] || { echo "Timed out after 90 minutes. The fault is STILL IN PLACE. Check the web app, then revert by hand."; exit 1; }

echo "Investigation $task has concluded and been quiet for 5 minutes. Reverting."
zsh /tmp/lab2-fault.sh revert $FAULT

d=$OUT/$RUN; mkdir -p $d
aws devops-agent get-backlog-task --agent-space-id $SPACE --task-id $task --output json > $d/task.json
aws devops-agent list-executions --agent-space-id $SPACE --task-id $task --output json > $d/executions.json
for ex in $(python3 -c 'import json,sys
def w(x):
    if isinstance(x,dict):
        for k,v in x.items():
            if k=="executionId" and isinstance(v,str): yield v
            else: yield from w(v)
    elif isinstance(x,list):
        for i in x: yield from w(i)
print("\n".join(dict.fromkeys(w(json.load(open(sys.argv[1]))))))' $d/executions.json); do
  aws devops-agent list-journal-records --agent-space-id $SPACE --execution-id $ex --output json > $d/journal-$ex.json
done
echo "Exported to $d. Tell Kiro: done $RUN"
