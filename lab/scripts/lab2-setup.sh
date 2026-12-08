#!/bin/zsh
source "${LAB_ENV:-$HOME/.backup-lab.env}" 2>/dev/null || { echo "Missing ${LAB_ENV:-$HOME/.backup-lab.env}. Copy lab/lab.env.example there and fill it in."; exit 1; }
# Builds the neutral-name lab ("orders" app) next to the fi- lab. Safe to re-run: reuses what exists.
set -u
export AWS_PROFILE=$LAB_PROFILE AWS_REGION=$LAB_REGION
ACCT=$LAB_ACCOUNT
[ "$(aws sts get-caller-identity --query Account --output text)" = "$ACCT" ] || { echo "WRONG ACCOUNT - stopping"; exit 1; }

# KMS key for the vault
KEY_ID=$(aws kms list-aliases --query "Aliases[?AliasName=='alias/orders-backup-key'].TargetKeyId | [0]" --output text)
if [ -z "$KEY_ID" ] || [ "$KEY_ID" = "None" ]; then
  KEY_ID=$(aws kms create-key --description "orders backup vault key" --tags TagKey=app,TagValue=orders --query KeyMetadata.KeyId --output text) || exit 1
  aws kms create-alias --alias-name alias/orders-backup-key --target-key-id $KEY_ID
  echo "Created key $KEY_ID"
fi
KEY_ARN=arn:aws:kms:us-east-1:${ACCT}:key/$KEY_ID

# Vault
aws backup describe-backup-vault --backup-vault-name orders-vault >/dev/null 2>&1 || \
  aws backup create-backup-vault --backup-vault-name orders-vault --encryption-key-arn $KEY_ARN --backup-vault-tags app=orders || exit 1

# Backup role
if ! aws iam get-role --role-name orders-backup-role >/dev/null 2>&1; then
  aws iam create-role --role-name orders-backup-role --tags Key=app,Value=orders \
    --assume-role-policy-document '{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"backup.amazonaws.com"},"Action":"sts:AssumeRole"}]}' >/dev/null || exit 1
  aws iam attach-role-policy --role-name orders-backup-role --policy-arn arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup
  aws iam put-role-policy --role-name orders-backup-role --policy-name orders-backup-kms --policy-document "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Action\":[\"kms:Decrypt\",\"kms:DescribeKey\",\"kms:GenerateDataKey*\",\"kms:ReEncrypt*\",\"kms:CreateGrant\"],\"Resource\":\"$KEY_ARN\"}]}"
  echo "Created role orders-backup-role; waiting 15s for IAM"; sleep 15
fi
ROLE_ARN=arn:aws:iam::${ACCT}:role/orders-backup-role

# EFS file system
FS=$(aws efs describe-file-systems --query "FileSystems[?Name=='orders-efs' && LifeCycleState!='deleted'].FileSystemId | [0]" --output text)
if [ -z "$FS" ] || [ "$FS" = "None" ]; then
  FS=$(aws efs create-file-system --encrypted --tags Key=Name,Value=orders-efs Key=app,Value=orders --query FileSystemId --output text) || exit 1
  echo "Created EFS $FS"
fi
for i in {1..20}; do st=$(aws efs describe-file-systems --file-system-id $FS --query 'FileSystems[0].LifeCycleState' --output text); [ "$st" = "available" ] && break; sleep 10; done
echo "EFS $FS: $st"; [ "$st" = "available" ] || exit 1
EFS_ARN=arn:aws:elasticfilesystem:us-east-1:${ACCT}:file-system/$FS

cat > /tmp/lab2-env.sh <<EOF
export AWS_PROFILE=$LAB_PROFILE AWS_REGION=$LAB_REGION
export SPACE=$LAB_SPACE
export KEY_ID=$KEY_ID KEY_ARN=$KEY_ARN ROLE_ARN=$ROLE_ARN FS=$FS EFS_ARN=$EFS_ARN VAULT=orders-vault
EOF

# Clean backup
JOB=$(aws backup start-backup-job --backup-vault-name orders-vault --resource-arn "$EFS_ARN" --iam-role-arn "$ROLE_ARN" --lifecycle DeleteAfterDays=7 --query BackupJobId --output text) || exit 1
echo "export CLEAN_JOB=$JOB" >> /tmp/lab2-env.sh
echo "Clean job $JOB"
for i in {1..30}; do st=$(aws backup describe-backup-job --backup-job-id $JOB --query State --output text); case $st in COMPLETED|FAILED|ABORTED|EXPIRED) break;; esac; sleep 20; done
aws backup describe-backup-job --backup-job-id $JOB --query '{State:State,Msg:StatusMessage}'
