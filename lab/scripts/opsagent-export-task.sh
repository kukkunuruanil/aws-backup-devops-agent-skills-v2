#!/bin/zsh
source "${LAB_ENV:-$HOME/.backup-lab.env}" 2>/dev/null || { echo "Missing ${LAB_ENV:-$HOME/.backup-lab.env}. Copy lab/lab.env.example there and fill it in."; exit 1; }
# Read-only. Exports one investigation and its journal.   zsh /tmp/opsagent-export-task.sh <task-id> <label>
export AWS_PROFILE=$LAB_PROFILE AWS_REGION=$LAB_REGION
SPACE=$LAB_SPACE
T=${1:?task id}; L=${2:?label}; d=/tmp/opsagent-export-run/$L; mkdir -p $d
aws devops-agent get-backlog-task --agent-space-id $SPACE --task-id $T --output json > $d/task.json
aws devops-agent list-executions --agent-space-id $SPACE --task-id $T --output json > $d/executions.json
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
echo "Exported $T to $d"
