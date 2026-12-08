#!/bin/zsh
source "${LAB_ENV:-$HOME/.backup-lab.env}" 2>/dev/null || { echo "Missing ${LAB_ENV:-$HOME/.backup-lab.env}. Copy lab/lab.env.example there and fill it in."; exit 1; }
# Runs the clean backup of the neutral-name ("orders") lab. Read-only checks first, then one backup job.
# Output is also saved to /tmp/lab2-clean-job.log for Kiro to read.
set -u
exec > >(tee /tmp/lab2-clean-job.log) 2>&1
source /tmp/lab2-env.sh || { echo "Missing /tmp/lab2-env.sh - run /tmp/lab2-setup.sh first"; exit 1; }
[ "$(aws sts get-caller-identity --query Account --output text)" = "$LAB_ACCOUNT" ] || { echo "WRONG ACCOUNT - stopping"; exit 1; }

echo "Key:   $(aws kms describe-key --key-id $KEY_ID --query KeyMetadata.KeyState --output text 2>&1)"
echo "Vault: $(aws backup describe-backup-vault --backup-vault-name $VAULT --query BackupVaultName --output text 2>&1)"
echo "EFS:   $(aws efs describe-file-systems --file-system-id $FS --query 'FileSystems[0].LifeCycleState' --output text 2>&1)"
echo "Role policies: $(aws iam list-attached-role-policies --role-name orders-backup-role --query 'AttachedPolicies[].PolicyName' --output text 2>&1)"

out=$(aws backup start-backup-job --backup-vault-name $VAULT --resource-arn "$EFS_ARN" --iam-role-arn "$ROLE_ARN" \
      --lifecycle DeleteAfterDays=7 --query BackupJobId --output text 2>&1)
if [[ $out == *AccessDenied* || $out == *"Insufficient privileges"* ]]; then
  echo "START DENIED: $out"
  echo "Most likely cause: the OpsAgent-Role user can't pass orders-backup-role to AWS Backup."
  echo "Add this statement to the user's policy in the IAM console, wait a minute, and run this script again:"
  echo '{"Effect":"Allow","Action":"iam:PassRole","Resource":"arn:aws:iam::'"$LAB_ACCOUNT"':role/orders-backup-role","Condition":{"StringEquals":{"iam:PassedToService":"backup.amazonaws.com"}}}'
  exit 1
fi
[[ $out == *-*-*-* ]] || { echo "START FAILED: $out"; exit 1; }
JOB=$out
grep -q CLEAN_JOB /tmp/lab2-env.sh && sed -i '' "s/^export CLEAN_JOB=.*/export CLEAN_JOB=$JOB/" /tmp/lab2-env.sh || echo "export CLEAN_JOB=$JOB" >> /tmp/lab2-env.sh
echo "Clean job $JOB started; waiting up to 10 minutes"
for i in {1..30}; do
  st=$(aws backup describe-backup-job --backup-job-id $JOB --query State --output text)
  case $st in COMPLETED|FAILED|ABORTED|EXPIRED) break;; esac
  sleep 20
done
aws backup describe-backup-job --backup-job-id $JOB --query '{State:State,Msg:StatusMessage}'
