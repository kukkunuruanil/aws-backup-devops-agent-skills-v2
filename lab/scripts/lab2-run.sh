#!/bin/zsh
source "${LAB_ENV:-$HOME/.backup-lab.env}" 2>/dev/null || { echo "Missing ${LAB_ENV:-$HOME/.backup-lab.env}. Copy lab/lab.env.example there and fill it in."; exit 1; }
# One complete run: wait until the account is quiet, inject the fault, wait for the investigation to conclude,
# revert, and export the journal.   zsh /tmp/lab2-run.sh <fault> <run-id>
#   faults: key-disabled | vault-lock | role-policy-detached | stopped-by-user
# Output is also appended to /tmp/lab2-run.log for Kiro to read.
set -u
exec > >(tee -a /tmp/lab2-run.log) 2>&1
export AWS_PROFILE=$LAB_PROFILE AWS_REGION=$LAB_REGION
SPACE=$LAB_SPACE
FAULT=${1:?fault}; RUN=${2:?run id}
echo; echo "######## $(date -u +%FT%TZ) run $RUN ($FAULT)"
[ "$(aws sts get-caller-identity --query Account --output text)" = "$LAB_ACCOUNT" ] || { echo "WRONG ACCOUNT - stopping"; exit 1; }

# Isolation check: the EventBridge rule must only match this account while testing. Other connected accounts send
# AWS Backup failures about every hour, and the agent links nearby failures into one investigation (RPD-B2).
pat=$(aws events describe-rule --name BackupFailures-TriggerInvestigation --query EventPattern --output text)
if ! echo "$pat" | grep -q '"account"' || ! echo "$pat" | grep -q "$LAB_ACCOUNT"; then
  echo "STOP: the rule BackupFailures-TriggerInvestigation still receives events from other accounts."
  echo "Add \"account\": [\"$LAB_ACCOUNT\"] to its event pattern in the EventBridge console, then run this again."
  echo "Current pattern: $pat"
  exit 1
fi

# Quiet gate: no investigation for this account in the last 30 minutes, none still running,
# and not near the daily S3 backup failures of the existing OpsAgent-Plan (about 05:5x and 17:5x UTC).
gate() {
  aws devops-agent list-backlog-tasks --agent-space-id $SPACE --output json | python3 -c '
import json, sys
from datetime import datetime, timezone
now = datetime.now(timezone.utc); newest = None; active = None
for t in json.load(sys.stdin)["tasks"]:
    if __import__("os").environ["LAB_ACCOUNT"] not in t.get("description", "") or t.get("taskType") != "INVESTIGATION": continue
    c = datetime.fromisoformat(t["createdAt"]); u = datetime.fromisoformat(t["updatedAt"])
    newest = max(newest, c) if newest else c
    if t["status"] not in ("COMPLETED", "LINKED", "CANCELED", "FAILED"): active = t["taskId"]
    if (now - u).total_seconds() < 600: active = active or t["taskId"]
mins = (now - newest).total_seconds() / 60 if newest else 999
hm = now.hour * 60 + now.minute
for lo, hi in ((5*60+30, 6*60+30), (17*60+30, 18*60+30)):
    if lo <= hm <= hi: print("WAIT blackout window for the OpsAgent-Plan S3 failures (until %02d:%02d UTC)" % (hi // 60, hi % 60)); sys.exit()
if active: print("WAIT investigation %s still active or updated in the last 10 minutes" % active[:8]); sys.exit()
if mins < 30: print("WAIT last investigation started %d minutes ago, need 30" % mins); sys.exit()
print("OK")'
}
while true; do
  g=$(gate); [ "$g" = "OK" ] && break
  echo "$(date -u +%TZ) $g"; sleep 120
done
echo "$(date -u +%TZ) gate OK"

out=/tmp/lab2-run-$RUN.out; : > $out
zsh /tmp/lab2-fault.sh inject $FAULT $RUN 2>&1 | tee $out
rc=${pipestatus[1]}
[ $rc -eq 0 ] || { echo "inject failed (exit $rc) - stopping. Check the lab state with: zsh /tmp/lab2-fault.sh revert $FAULT"; exit 1; }
grep -q "VOID RUN" $out && { echo "Run $RUN is VOID (job completed, no failure). Nothing more to do."; exit 0; }

hook=$(grep -o 'webhook [0-9:]*Z' $out | tail -1 | sed 's/webhook //; s/Z//')
[ -n "$hook" ] || { echo "No webhook time found. The fault is STILL IN PLACE. Find the investigation in the web app, then revert: zsh /tmp/lab2-fault.sh revert $FAULT"; exit 1; }
zsh /tmp/lab2-wait-and-revert.sh $FAULT $RUN $hook $(date -u +%F)
echo "######## $(date -u +%FT%TZ) run $RUN finished"
