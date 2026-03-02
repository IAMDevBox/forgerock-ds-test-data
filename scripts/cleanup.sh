#!/bin/bash
# cleanup.sh — Remove test data from ForgeRock DS by base DN
# WARNING: This deletes LDAP entries. Use only in non-production environments.
# Usage: ./scripts/cleanup.sh [OPTIONS]

set -euo pipefail

HOST="localhost"
PORT=1636
BIND_DN="cn=Directory Manager"
BIND_PASSWORD="password"
BASE_DN="dc=example,dc=com"
DRY_RUN=false

usage() {
  cat <<EOF
Usage: $0 [OPTIONS]

Options:
  --host HOST         DS hostname (default: localhost)
  --port PORT         DS port (default: 1636)
  --bind-dn DN        Bind DN (default: "cn=Directory Manager")
  --bind-password PW  Bind password (default: password)
  --base-dn DN        Base DN to clean up (default: dc=example,dc=com)
  --dry-run           List entries that would be deleted without deleting them
  --help              Show this help

WARNING: This permanently deletes LDAP entries. Intended for dev/test only.
EOF
  exit 0
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --host)           HOST="$2"; shift 2 ;;
    --port)           PORT="$2"; shift 2 ;;
    --bind-dn)        BIND_DN="$2"; shift 2 ;;
    --bind-password)  BIND_PASSWORD="$2"; shift 2 ;;
    --base-dn)        BASE_DN="$2"; shift 2 ;;
    --dry-run)        DRY_RUN=true; shift ;;
    --help)           usage ;;
    *) echo "Unknown option: $1"; usage ;;
  esac
done

LDAP_URL="ldaps://${HOST}:${PORT}"

echo "Cleanup target: ${BASE_DN} on ${LDAP_URL}"

if [[ "$DRY_RUN" == true ]]; then
  echo "(DRY RUN — listing entries that would be deleted)"
  ldapsearch \
    -H "$LDAP_URL" \
    -D "$BIND_DN" \
    -w "$BIND_PASSWORD" \
    --useSSL --trustAll \
    -b "$BASE_DN" \
    "(objectClass=*)" dn | grep "^dn:" | wc -l
  echo "entries found. Run without --dry-run to delete."
  exit 0
fi

echo "Deleting all entries under $BASE_DN..."
ldapdelete \
  -H "$LDAP_URL" \
  -D "$BIND_DN" \
  -w "$BIND_PASSWORD" \
  --useSSL --trustAll \
  --deleteSubtree \
  "$BASE_DN"

echo "Cleanup complete."
