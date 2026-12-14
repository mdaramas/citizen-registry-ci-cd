#!/usr/bin/env bash
# Έλεγχοι σύνταξης/σχήματος χωρίς δημιουργία Azure υποδομής.
set -euo pipefail
cd "$(dirname "$0")"
for f in 01-preparation/scripts/*.sh 01-preparation/scripts/*.sh.tftpl 02-deployment/templates/*.sh 02-deployment/templates/*.sh.tftpl; do
    bash -n "$f"
done
for phase in 01-preparation 02-deployment; do
    terraform -chdir="$phase" fmt
    terraform -chdir="$phase" init -backend=false -input=false
    terraform -chdir="$phase" validate
done
