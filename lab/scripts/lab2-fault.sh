#!/bin/zsh
source "${LAB_ENV:-$HOME/.backup-lab.env}" 2>/dev/null || { echo "Missing ${LAB_ENV:-$HOME/.backup-lab.env}. Copy lab/lab.env.example there and fill it in."; exit 1; }
# Baseline and skill fault runs in the "orders" lab.
#   zsh /tmp/lab2-fault.sh inject <fault> <run-id>    e.g. inject key-disabled KEY-B1
#   zsh /tmp/lab2-fault.sh revert <fault>
# Faults: key-disabled | key-policy-deny | role-policy-detached | vault-lock | stopped-by-user
# Run IDs ending -B<n> require every AWS Backup skill INACTIVE; -S<n> require the failure skill ACTIVE.
# The fault stays in place after inject. Revert only after the investigation has finished.
# Output is also saved to /tmp/lab2-fault.log for you to read.
set -u
exec > >(tee -a /tmp/lab2-fault.log) 2>&1
source /tmp/lab2-env.sh
ACCT=$LAB_ACCOUNT
FAIL_ID=$LAB_FAIL_SKILL
SUMMARY_ID=$LAB_SUMMARY_SKILL
ACTION=${1:?inject or revert}; FAULT=${2:?fault name}; RUN=${3:-}
echo; echo "===== $(date -u +%FT%TZ) $ACTION $FAULT $RUN"
[ "$(aws sts get-caller-identity --query Account --output text)" = "$ACCT" ] || { echo "WRONG ACCOUNT - stopping"; exit 1; }

skill_status() { aws devops-agent list-assets --agent-space-id $SPACE --asset-type skill --query "items[?assetId=='$1'].metadata.status | [0]" --output text; }

clean_state() {
  local ok=1
  [ "$(aws kms describe-key --key-id $KEY_ID --query KeyMetadata.KeyState --output text)" = "Enabled" ] || { echo "Not clean: key not Enabled"; ok=0; }
  aws iam list-attached-role-policies --role-name orders-backup-role --query 'AttachedPolicies[].PolicyName' --output text | grep -q AWSBackupServiceRolePolicyForBackup || { echo "Not clean: role policy detached"; ok=0; }
  [ "$(aws backup describe-backup-vault --backup-vault-name $VAULT --query 'Locked' --output text)" = "False" ] || { echo "Not clean: vault is locked"; ok=0; }
  aws kms get-key-policy --key-id $KEY_ID --policy-name default --query Policy --output text | grep -q LabDenyBackupRole && { echo "Not clean: key policy has the deny statement"; ok=0; }
  [ $ok = 1 ]
}

start_job() {  # $1 = DeleteAfterDays
  aws backup start-backup-job --backup-vault-name $VAULT --resource-arn "$EFS_ARN" --iam-role-arn "$ROLE_ARN" \
    --lifecycle DeleteAfterDays=$1 --query BackupJobId --output text
}

wait_job() {
  local st
  for i in {1..45}; do
    st=$(aws backup describe-backup-job --backup-job-id $1 --query State --output text)
    case $st in COMPLETED|FAILED|ABORTED|EXPIRED) break;; esac
    sleep 20
  done
  aws backup describe-backup-job --backup-job-id $1 --query '{Job:BackupJobId,State:State,Msg:StatusMessage,Created:CreationDate}'
}

if [ "$ACTION" = "inject" ]; then
  [ -n "$RUN" ] || { echo "Give a run ID, for example KEY-B1"; exit 1; }
  f=$(skill_status $FAIL_ID); u=$(skill_status $SUMMARY_ID)
  echo "Failure skill: $f   Incident summary skill: $u"
  if [[ $RUN == *-B* ]]; then [ "$f" = "INACTIVE" ] && [ "$u" = "INACTIVE" ] || { echo "Baseline run needs both skills INACTIVE - stopping"; exit 1; }
  elif [[ $RUN == *-S* ]]; then [ "$f" = "ACTIVE" ] || { echo "Skill run needs the failure skill ACTIVE - stopping"; exit 1; }
  else echo "Run ID must contain -B or -S"; exit 1; fi
  clean_state || { echo "Revert the previous fault first - stopping"; exit 1; }

  DAYS=7
  case $FAULT in
    key-disabled)        aws kms disable-key --key-id $KEY_ID ;;
    key-policy-deny)
      aws kms get-key-policy --key-id $KEY_ID --policy-name default --query Policy --output text > /tmp/lab2-keypolicy-orig.json
      python3 - <<PY
import json
p=json.load(open("/tmp/lab2-keypolicy-orig.json"))
p["Statement"].append({"Sid":"LabDenyBackupRole","Effect":"Deny","Principal":{"AWS":"$ROLE_ARN"},
  "Action":["kms:Decrypt","kms:GenerateDataKey","kms:GenerateDataKeyWithoutPlaintext","kms:CreateGrant","kms:ReEncryptFrom","kms:ReEncryptTo","kms:DescribeKey"],"Resource":"*"})
json.dump(p,open("/tmp/lab2-keypolicy-fault.json","w"))
PY
      aws kms put-key-policy --key-id $KEY_ID --policy-name default --policy file:///tmp/lab2-keypolicy-fault.json ;;
    role-policy-detached) aws iam detach-role-policy --role-name orders-backup-role --policy-arn arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup ;;
    vault-lock)          aws backup put-backup-vault-lock-configuration --backup-vault-name $VAULT --min-retention-days 30 ;;
    stopped-by-user)     ;;
    *) echo "Unknown fault"; exit 1 ;;
  esac
  echo "Fault injected at $(date -u +%TZ). Waiting 4 minutes before the job, so the change and the job aren't back to back."
  sleep 240
  JOB=$(start_job $DAYS) || { echo "Job start failed: $JOB"; exit 1; }
  echo "export ${RUN//-/_}_JOB=$JOB" >> /tmp/lab2-env.sh
  echo "$RUN job $JOB started at $(date -u +%TZ)"
  if [ "$FAULT" = "stopped-by-user" ]; then
    # The orders EFS is empty, so a job finishes in seconds. Stop it at once and retry for up to 20 seconds.
    for i in {1..20}; do
      if aws backup stop-backup-job --backup-job-id $JOB >/dev/null 2>&1; then echo "Stopped by user at $(date -u +%TZ)"; break; fi
      sleep 1
    done
  fi
  T0=$(date +%s)
  wait_job $JOB
  if [ "$(aws backup describe-backup-job --backup-job-id $JOB --query State --output text)" = "COMPLETED" ]; then
    echo "VOID RUN: the job COMPLETED, so no failure event and no investigation. Reverting the fault now."
    zsh /tmp/lab2-fault.sh revert $FAULT
    exit 0
  fi
  echo "Waiting 90 seconds for the bridge Lambda..."; sleep 90
  aws logs filter-log-events --log-group-name /aws/lambda/BackupFailureBridge --start-time $(( (T0 - 900) * 1000 )) \
    --filter-pattern '"Webhook response"' --query 'events[].[timestamp,message]' --output text \
    | while read t m; do [ -n "$t" ] && echo "  webhook $(date -u -r $((t/1000)) +%TZ) $m"; done
  echo "Fault is still in place. Watch the investigation, don't chat or give feedback, then run:"
  echo "  zsh /tmp/lab2-fault.sh revert $FAULT"

elif [ "$ACTION" = "revert" ]; then
  case $FAULT in
    key-disabled)        aws kms enable-key --key-id $KEY_ID ;;
    key-policy-deny)     [ -s /tmp/lab2-keypolicy-orig.json ] || { echo "Original key policy file missing - stopping"; exit 1; }
                         aws kms put-key-policy --key-id $KEY_ID --policy-name default --policy file:///tmp/lab2-keypolicy-orig.json ;;
    role-policy-detached) aws iam attach-role-policy --role-name orders-backup-role --policy-arn arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup ;;
    vault-lock)          aws backup delete-backup-vault-lock-configuration --backup-vault-name $VAULT ;;
    stopped-by-user)     ;;
    *) echo "Unknown fault"; exit 1 ;;
  esac
  sleep 10
  clean_state && echo "Clean state confirmed. Ready for the next run." || echo "NOT CLEAN - check the state before the next run"
else
  echo "First argument must be inject or revert"
fi
