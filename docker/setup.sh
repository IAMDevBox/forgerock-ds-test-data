#!/bin/bash
# setup.sh — Bootstrap script that runs on DS container first start
# Generates 1000 test users via make-ldif and imports them
# Mounted at /docker-entrypoint-init.d/50-load-test-data.sh

set -euo pipefail

DS_HOME="/opt/opendj"
SUFFIX="dc=example,dc=com"
LDIF_OUTPUT="/tmp/test-data.ldif"

echo "[setup] Waiting for DS to be ready..."
for i in $(seq 1 30); do
  if "$DS_HOME/bin/ldapsearch" \
    -H ldap://localhost:1389 \
    -D "cn=Directory Manager" -w password \
    -b "$SUFFIX" "(objectClass=domain)" dn >/dev/null 2>&1; then
    echo "[setup] DS is ready."
    break
  fi
  echo "[setup] Attempt $i/30 — DS not ready yet, waiting 5s..."
  sleep 5
done

# Check if test data already exists (idempotent)
USER_COUNT=$("$DS_HOME/bin/ldapsearch" \
  -H ldap://localhost:1389 \
  -D "cn=Directory Manager" -w password \
  -b "ou=people,$SUFFIX" "(objectClass=inetOrgPerson)" uid 2>/dev/null | grep -c "^uid:" || true)

if [[ "$USER_COUNT" -gt 0 ]]; then
  echo "[setup] Test data already loaded ($USER_COUNT users). Skipping."
  exit 0
fi

echo "[setup] Generating 1000 test users with make-ldif..."
"$DS_HOME/bin/make-ldif" \
  --templateFile /tmp/ldif-templates/users-basic.template \
  --numThreads 1 \
  --ldifFile "$LDIF_OUTPUT"

echo "[setup] Importing LDIF into DS..."
"$DS_HOME/bin/ldapmodify" \
  -H ldap://localhost:1389 \
  -D "cn=Directory Manager" -w password \
  --defaultAdd \
  -f "$LDIF_OUTPUT"

IMPORTED=$(grep -c "^dn:" "$LDIF_OUTPUT" || true)
echo "[setup] Done! Imported $IMPORTED entries."

# Cleanup temp file
rm -f "$LDIF_OUTPUT"
