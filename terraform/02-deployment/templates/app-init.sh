#!/usr/bin/env bash
set -euo pipefail
set -a
source /etc/citizen/cloud.env
set +a
# Περιμένουμε όχι μόνο να ανοίξει η θύρα αλλά να ολοκληρωθεί το schema.
for ((i=0; i<180; i++)); do
    if PGPASSWORD="$DB_PASSWORD" PGSSLMODE=require PGCONNECT_TIMEOUT=5 psql -h "$DB_HOST" -U "$DB_USER" -d citizensdb -Atqc "SELECT to_regclass('public.citizens') IS NOT NULL" 2>/dev/null | grep -qx t; then
        systemctl daemon-reload
        systemctl enable --now citizen.service
        exit 0
    fi
    sleep 5
done
echo 'Database schema not ready' >&2
exit 1

