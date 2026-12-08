#!/bin/zsh
source "${LAB_ENV:-$HOME/.backup-lab.env}" 2>/dev/null || { echo "Missing ${LAB_ENV:-$HOME/.backup-lab.env}. Copy lab/lab.env.example there and fill it in."; exit 1; }
# Read-only. Shows whether the weekly review custom agent exists, what it is configured with, and the newest tasks of any type.
# Output also saved to /tmp/lab2-check-agent.log
set -u
exec > >(tee -a /tmp/lab2-check-agent.log) 2>&1
export AWS_PROFILE=$LAB_PROFILE AWS_REGION=$LAB_REGION
SPACE=$LAB_SPACE
echo "== $(date -u +%FT%TZ) custom agents"
aws devops-agent list-assets --agent-space-id $SPACE --asset-type custom_agent --output json | python3 -c '
import json,sys
items=json.load(sys.stdin).get("items",[])
if not items: print("  none found")
want={__import__("os").environ["LAB_COVERAGE_SKILL"]:"coverage-review",__import__("os").environ["LAB_STANDARDS_SKILL"]:"standards-compliance",__import__("os").environ["LAB_COST_SKILL"]:"cost-optimization",__import__("os").environ["LAB_STANDARDS_STORE"]:"backup-standards store"}
for a in items:
    m=a["metadata"]; print("  ",a["assetId"],m.get("name"),"| status:",m.get("status"))
    have=set(m.get("skills",[]))|set(m.get("memory_stores",[]))
    for k,v in want.items(): print("     ",("attached " if k in have else "MISSING  "),v)
    print("      tools:",m.get("tools"))'
echo "== newest 6 tasks, any type"
aws devops-agent list-backlog-tasks --agent-space-id $SPACE --output json | python3 -c '
import json,sys
ts=sorted(json.load(sys.stdin)["tasks"],key=lambda t:t["createdAt"],reverse=True)[:6]
for t in ts: print("  ",t["createdAt"][:19],t["taskId"][:8],t.get("taskType"),t["status"],t["title"][:70])'
echo "== triggers"
aws devops-agent list-triggers --agent-space-id $SPACE --output text 2>&1 | head -5
