#!/bin/zsh
source "${LAB_ENV:-$HOME/.backup-lab.env}" 2>/dev/null || { echo "Missing ${LAB_ENV:-$HOME/.backup-lab.env}. Copy lab/lab.env.example there and fill it in."; exit 1; }
# Runs several runs one after another (each waits for a quiet account first).
#   zsh /tmp/lab2-batch.sh baseline-missing    SBU-B2 and RPD-B3   (skills must be INACTIVE; SBU-B1 and RPD-B2 were void)
#   zsh /tmp/lab2-batch.sh skill-1             KD-S1, VL-S1, RPD-S1, SBU-S1   (failure skill must be ACTIVE)
#   zsh /tmp/lab2-batch.sh skill-2             KD-S2, VL-S2, RPD-S2, SBU-S2   (skill 1.0.1, same conditions)
# Tip: run it as  caffeinate -i zsh /tmp/lab2-batch.sh <phase>  so the Mac doesn't sleep.
set -u
case ${1:?phase} in
  baseline-missing) runs=("stopped-by-user SBU-B2" "role-policy-detached RPD-B3") ;;
  skill-1)          runs=("key-disabled KD-S1" "vault-lock VL-S1" "role-policy-detached RPD-S1" "stopped-by-user SBU-S1") ;;
  skill-2)          runs=("key-disabled KD-S2" "vault-lock VL-S2" "role-policy-detached RPD-S2" "stopped-by-user SBU-S2") ;;
  *) echo "Unknown phase"; exit 1 ;;
esac
for r in "${runs[@]}"; do
  zsh /tmp/lab2-run.sh ${=r} || { echo "Stopped at: $r"; exit 1; }
done
echo "Batch $1 finished at $(date -u +%TZ). Tell Kiro: batch $1 done"
