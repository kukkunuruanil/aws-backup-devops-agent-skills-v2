#!/bin/zsh
source "${LAB_ENV:-$HOME/.backup-lab.env}" 2>/dev/null || { echo "Missing ${LAB_ENV:-$HOME/.backup-lab.env}. Copy lab/lab.env.example there and fill it in."; exit 1; }
# Read-only. Exports AWS Ops Agent investigations (backlog tasks), their executions, and journal records
# to /tmp/opsagent-export/ so Kiro can read them. Changes nothing in AWS.
# Needs aidevops List*/Get* (the AWS managed AIDevOpsAgentReadOnlyAccess policy covers them).
set -u
export AWS_PROFILE=$LAB_PROFILE AWS_REGION=$LAB_REGION
SPACE=$LAB_SPACE
OUT=/tmp/opsagent-export
exec > >(tee /tmp/opsagent-export.log) 2>&1
[ "$(aws sts get-caller-identity --query Account --output text)" = "$LAB_ACCOUNT" ] || { echo "WRONG ACCOUNT - stopping"; exit 1; }
mkdir -p $OUT

aws devops-agent list-backlog-tasks --agent-space-id $SPACE --output json > $OUT/tasks.json 2>$OUT/tasks.err \
  || { echo "list-backlog-tasks failed:"; cat $OUT/tasks.err; echo "If AccessDenied: attach AIDevOpsAgentReadOnlyAccess to the OpsAgent-Role user."; exit 1; }

# Task IDs, whatever the field is called
python3 - $OUT/tasks.json > $OUT/task-ids.txt <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
def walk(x):
    if isinstance(x, dict):
        for k, v in x.items():
            if k in ("taskId", "id", "backlogTaskId") and isinstance(v, str): yield v
            else: yield from walk(v)
    elif isinstance(x, list):
        for i in x: yield from walk(i)
seen = []
for t in walk(d):
    if t not in seen: seen.append(t)
print("\n".join(seen))
PY
echo "Tasks found: $(wc -l < $OUT/task-ids.txt | tr -d ' ')"

while read -r task; do
  [ -z "$task" ] && continue
  dir=$OUT/$task; mkdir -p $dir
  aws devops-agent get-backlog-task --agent-space-id $SPACE --task-id "$task" --output json > $dir/task.json 2>$dir/task.err || { echo "  $task: get-backlog-task failed"; continue; }
  aws devops-agent list-executions --agent-space-id $SPACE --task-id "$task" --output json > $dir/executions.json 2>$dir/executions.err || { echo "  $task: list-executions failed"; continue; }
  python3 -c '
import json,sys
d=json.load(open(sys.argv[1]))
def walk(x):
    if isinstance(x,dict):
        for k,v in x.items():
            if k in ("executionId","id") and isinstance(v,str): yield v
            else: yield from walk(v)
    elif isinstance(x,list):
        for i in x: yield from walk(i)
print("\n".join(dict.fromkeys(walk(d))))' $dir/executions.json > $dir/execution-ids.txt
  n=0
  while read -r ex; do
    [ -z "$ex" ] && continue
    aws devops-agent list-journal-records --agent-space-id $SPACE --execution-id "$ex" --output json > $dir/journal-$ex.json 2>$dir/journal-$ex.err && n=$((n+1))
  done < $dir/execution-ids.txt
  echo "  $task: $(wc -l < $dir/execution-ids.txt | tr -d ' ') executions, $n journals exported"
done < $OUT/task-ids.txt
echo "Done. Files are in $OUT"
