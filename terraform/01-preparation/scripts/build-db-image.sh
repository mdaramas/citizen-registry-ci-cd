#!/usr/bin/env bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get -o Acquire::Retries=5 update
apt-get -o Acquire::Retries=5 install -y ca-certificates curl openssl
install -d -m 0755 /usr/share/postgresql-common/pgdg
curl -fsSL --retry 5 https://www.postgresql.org/media/keys/ACCC4CF8.asc -o /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc
chmod 0644 /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc
echo 'deb [signed-by=/usr/share/postgresql-common/pgdg/apt.postgresql.org.asc] https://apt.postgresql.org/pub/repos/apt noble-pgdg main' > /etc/apt/sources.list.d/pgdg.list
apt-get -o Acquire::Retries=5 update
# Δεν δημιουργούμε cluster μέσα στην εικόνα: κάθε deployed VM αποκτά δικό του.
apt-get -o Acquire::Retries=5 install -y postgresql-common
sed -i 's/^#\?create_main_cluster.*/create_main_cluster = false/' /etc/postgresql-common/createcluster.conf
grep -q '^create_main_cluster = false' /etc/postgresql-common/createcluster.conf || echo 'create_main_cluster = false' >> /etc/postgresql-common/createcluster.conf
apt-get -o Acquire::Retries=5 install -y postgresql-19 postgresql-client-19
if pg_lsclusters --no-header | grep -q '^19[[:space:]]'; then pg_dropcluster --stop 19 main; fi
/usr/lib/postgresql/19/bin/postgres --version
apt-get clean

