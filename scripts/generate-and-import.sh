#!/bin/bash
# generate-and-import.sh — Generate LDIF and import directly into ForgeRock DS
# Usage: ./scripts/generate-and-import.sh [OPTIONS]

set -euo pipefail

TEMPLATE="templates/users-basic.template"
COUNT=1000
HOST="localhost"
PORT=1636
BIND_DN="cn=Directory Manager"
BIND_PASSWORD="password"
SUFFIX="dc=example,dc=com"
USE_SSL=true
DS_HOME="${DS_HOME:-/opt/opendj}"
TMPFILE="/tmp/ds-test-data-$$.ldif"

usage() {
  cat <<EOF
Usage: $0 [OPTIONS]

Options:
  --template FILE     make-ldif template file (default: templates/users-basic.template)
  --count N           Number of entries to generate (default: 1000)
  --host HOST         DS hostname (default: localhost)
  --port PORT         DS LDAP(S) port (default: 1636 for SSL)
  --bind-dn DN        Bind DN (default: "cn=Directory Manager")
  --bind-password PW  Bind password (default: password)
  --suffix DN         Base DN suffix (default: dc=example,dc=com)
  --no-ssl            Use plain LDAP instead of LDAPS
  --ds-home PATH      ForgeRock DS installation dir (default: /opt/opendj, or \$DS_HOME)
  --help              Show this help message

Examples:
  $0 --count 5000 --host ds.corp.example.com --bind-password "admin-password"
  $0 --count 100 --template templates/service-accounts.template --no-ssl --port 1389
EOF
  exit 0
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --template)       TEMPLATE="$2"; shift 2 ;;
    --count)          COUNT="$2"; shift 2 ;;
    --host)           HOST="$2"; shift 2 ;;
    --port)           PORT="$2"; shift 2 ;;
    --bind-dn)        BIND_DN="$2"; shift 2 ;;
    --bind-password)  BIND_PASSWORD="$2"; shift 2 ;;
    --suffix)         SUFFIX="$2"; shift 2 ;;
    --no-ssl)         USE_SSL=false; shift ;;
    --ds-home)        DS_HOME="$2"; shift 2 ;;
    --help)           usage ;;
    *) echo "Unknown option: $1"; usage ;;
  esac
done

MAKE_LDIF="${DS_HOME}/bin/make-ldif"

if [[ ! -f "$MAKE_LDIF" ]]; then
  echo "ERROR: make-ldif not found at ${MAKE_LDIF}"
  exit 1
fi

# Determine LDAP URL
if [[ "$USE_SSL" == true ]]; then
  LDAP_URL="ldaps://${HOST}:${PORT}"
  SSL_OPTS="--useSSL --trustAll"
else
  LDAP_URL="ldap://${HOST}:${PORT}"
  SSL_OPTS=""
fi

echo "Step 1: Generating LDIF data..."
"$MAKE_LDIF" \
  --templateFile "$TEMPLATE" \
  --numThreads 1 \
  --ldifFile "$TMPFILE"

ENTRY_COUNT=$(grep -c "^dn:" "$TMPFILE" || true)
echo "  Generated ${ENTRY_COUNT} entries → ${TMPFILE}"
echo ""

echo "Step 2: Importing into ForgeRock DS..."
echo "  Target : ${LDAP_URL}"
echo "  Bind DN: ${BIND_DN}"
echo ""

ldapmodify \
  -H "$LDAP_URL" \
  -D "$BIND_DN" \
  -w "$BIND_PASSWORD" \
  $SSL_OPTS \
  --defaultAdd \
  -f "$TMPFILE"

echo ""
echo "Import complete! ${ENTRY_COUNT} entries loaded into ${LDAP_URL}"

# Cleanup temp file
rm -f "$TMPFILE"
echo "Temp LDIF cleaned up."
