#!/bin/zsh
source "${LAB_ENV:-$HOME/.backup-lab.env}" 2>/dev/null || { echo "Missing ${LAB_ENV:-$HOME/.backup-lab.env}. Copy lab/lab.env.example there and fill it in."; exit 1; }
# Seeds known posture gaps in the orders lab, or removes them.   zsh seed-posture-gaps.sh seed | cleanup
# Seeded gaps (tier-1 standard: daily, 35 to 365 days, cross-Region and cross-account copy, customer managed key):
#   P1 coverage   second tier-1 file system that no plan selects
#   P2 retention  tier-1 plan keeps backups 7 days
#   P3 copies     that plan has no copy action
#   P4 Vault Lock the vault it writes to is not locked
#   P5 encryption that vault uses the AWS Backup managed key
#   (P4 and P5 need a tier-1 recovery point in that vault, so seed also starts one on-demand backup.)
#   P6 cost       tier-3 plan keeps backups 120 days (a cost observation, NOT a posture gap)
# Output also saved to /tmp/seed-posture-gaps.log
set -u
exec > >(tee -a /tmp/seed-posture-gaps.log) 2>&1
source /tmp/lab2-env.sh
ACCT=$LAB_ACCOUNT
[ "$(aws sts get-caller-identity --query Account --output text)" = "$ACCT" ] || { echo "WRONG ACCOUNT - stopping"; exit 1; }
ROLE=arn:aws:iam::${ACCT}:role/orders-backup-role
case ${1:?seed or cleanup} in
seed)
  aws efs tag-resource --resource-id $FS --tags Key=backup-tier,Value=tier-1 || exit 1
  FS2=$(aws efs describe-file-systems --query "FileSystems[?Name=='orders-efs-uncovered' && LifeCycleState!='deleted'].FileSystemId | [0]" --output text)
  if [ -z "$FS2" ] || [ "$FS2" = "None" ]; then
    FS2=$(aws efs create-file-system --encrypted --tags Key=Name,Value=orders-efs-uncovered Key=backup-tier,Value=tier-1 --query FileSystemId --output text) || exit 1
  fi
  echo "export FS2=$FS2" >> /tmp/lab2-env.sh
  aws backup describe-backup-vault --backup-vault-name orders-vault-default >/dev/null 2>&1 || aws backup create-backup-vault --backup-vault-name orders-vault-default >/dev/null || exit 1
  # P4 and P5 only apply to a vault that holds tier-1 recovery points, so put one in orders-vault-default now.
  # (Untested addition: if it fails, run the same command by hand and wait for COMPLETED before the review.)
  JOB=$(aws backup start-backup-job --backup-vault-name orders-vault-default --resource-arn "arn:aws:elasticfilesystem:us-east-1:${ACCT}:file-system/$FS" --iam-role-arn "$ROLE" --lifecycle DeleteAfterDays=7 --query BackupJobId --output text) \
    && echo "On-demand job $JOB started. Wait for COMPLETED: aws backup describe-backup-job --backup-job-id $JOB --query State" \
    || echo "WARNING: on-demand job not started. P4 and P5 will be reported only partly until the vault holds a tier-1 recovery point."
  python3 - "$ACCT" "$FS" > /tmp/plan-tier1.json <<'PY'
import json,sys
print(json.dumps({"BackupPlanName":"orders-tier1-plan","Rules":[{"RuleName":"daily","TargetBackupVaultName":"orders-vault-default",
 "ScheduleExpression":"cron(0 5 ? * * *)","Lifecycle":{"DeleteAfterDays":7}}]}))
PY
  P1=$(aws backup create-backup-plan --backup-plan "file:///tmp/plan-tier1.json" --query BackupPlanId --output text) || exit 1
  python3 - "$ACCT" "$FS" "$P1" > /tmp/sel-tier1.json <<'PY'
import json,sys
acct,fs,pid=sys.argv[1:4]
print(json.dumps({"SelectionName":"orders-efs","IamRoleArn":"arn:aws:iam::%s:role/orders-backup-role"%acct,
 "Resources":["arn:aws:elasticfilesystem:us-east-1:%s:file-system/%s"%(acct,fs)]}))
PY
  aws backup create-backup-selection --backup-plan-id $P1 --backup-selection file:///tmp/sel-tier1.json >/dev/null || exit 1
  python3 - > /tmp/plan-tier3.json <<'PY'
import json
print(json.dumps({"BackupPlanName":"orders-tier3-plan","Rules":[{"RuleName":"weekly","TargetBackupVaultName":"orders-vault",
 "ScheduleExpression":"cron(0 6 ? * SUN *)","Lifecycle":{"DeleteAfterDays":120}}]}))
PY
  aws backup create-backup-plan --backup-plan file:///tmp/plan-tier3.json --query BackupPlanId --output text > /tmp/plan-tier3.id || exit 1
  echo "export TIER1_PLAN=$P1 TIER3_PLAN=$(cat /tmp/plan-tier3.id)" >> /tmp/lab2-env.sh
  echo "Seeded. Tier-1 plan $P1 (7 days, no copy, default-key vault). Uncovered tier-1 file system $FS2. Tier-3 plan at 120 days."
  echo "NOTE: the tier-1 plan runs daily at 05:00 UTC and writes to orders-vault-default. Run cleanup when the test is done." ;;
cleanup)
  source /tmp/lab2-env.sh
  for P in ${TIER1_PLAN:-} ${TIER3_PLAN:-}; do
    [ -z "$P" ] && continue
    for S in $(aws backup list-backup-selections --backup-plan-id $P --query 'BackupSelectionsList[].SelectionId' --output text); do aws backup delete-backup-selection --backup-plan-id $P --selection-id $S; done
    aws backup delete-backup-plan --backup-plan-id $P --query BackupPlanId --output text
  done
  echo "Plans removed. Recovery points in orders-vault-default (if any) must be deleted by hand before the vault can be deleted."
  echo "To remove the uncovered file system: aws efs delete-file-system --file-system-id ${FS2:-<id>}   (delete is a manual step, check first)"
  ;;
*) echo "Use seed or cleanup" ;;
esac
