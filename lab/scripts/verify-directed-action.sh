#!/bin/zsh
source "${LAB_ENV:-$HOME/.backup-lab.env}" 2>/dev/null || { echo "Missing ${LAB_ENV:-$HOME/.backup-lab.env}. Copy lab/lab.env.example there and fill it in."; exit 1; }
# Read-only. Shows who CloudTrail names for recent EnableKey, UpdateBackupPlan, and delete calls, with the source identity.
# Usage: zsh verify-directed-action.sh [minutes-back, default 120]   Output also saved to /tmp/verify-directed-action.log
set -u
exec > >(tee -a /tmp/verify-directed-action.log) 2>&1
export AWS_PROFILE=${AWS_PROFILE:-$LAB_PROFILE} AWS_REGION=${AWS_REGION:-$LAB_REGION}
M=${1:-120}
START=$(python3 -c "from datetime import datetime,timedelta,timezone;print((datetime.now(timezone.utc)-timedelta(minutes=$M)).strftime('%Y-%m-%dT%H:%M:%SZ'))")
for ev in EnableKey UpdateBackupPlan DeleteRecoveryPoint StartBackupJob; do
  echo "== $ev since $START"
  aws cloudtrail lookup-events --lookup-attributes AttributeKey=EventName,AttributeValue=$ev --start-time $START --output json | python3 -c '
import json,sys
for e in json.load(sys.stdin).get("Events",[]):
    d=json.loads(e["CloudTrailEvent"]); u=d.get("userIdentity",{}); sc=u.get("sessionContext",{})
    print(" ",d["eventTime"],"|",d["eventName"],"| principal:",u.get("arn"),"| sourceIdentity:",sc.get("sourceIdentity") or u.get("sourceIdentity"),"| error:",d.get("errorCode"))'
done
