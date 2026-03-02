#!/bin/bash
# generate.sh — Run make-ldif with a template to produce an LDIF file
# Usage: ./scripts/generate.sh [OPTIONS]

set -euo pipefail

TEMPLATE="templates/users-basic.template"
COUNT=1000
SUFFIX="dc=example,dc=com"
OUTPUT="output/generated.ldif"
DS_HOME="${DS_HOME:-/opt/opendj}"

usage() {
  cat <<EOF
Usage: $0 [OPTIONS]

Options:
  --template FILE    make-ldif template file (default: templates/users-basic.template)
  --count N          Number of primary records to generate (default: 1000)
  --suffix DN        LDAP base DN suffix (default: dc=example,dc=com)
  --output FILE      Output LDIF file path (default: output/generated.ldif)
  --ds-home PATH     ForgeRock DS installation dir (default: /opt/opendj, or \$DS_HOME)
  --help             Show this help message

Examples:
  $0 --count 5000 --template templates/users-realistic.template
  $0 --count 100 --template templates/service-accounts.template --output output/svc.ldif
  DS_HOME=/home/forgerock/ds $0 --count 10000
EOF
  exit 0
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --template)  TEMPLATE="$2"; shift 2 ;;
    --count)     COUNT="$2"; shift 2 ;;
    --suffix)    SUFFIX="$2"; shift 2 ;;
    --output)    OUTPUT="$2"; shift 2 ;;
    --ds-home)   DS_HOME="$2"; shift 2 ;;
    --help)      usage ;;
    *) echo "Unknown option: $1"; usage ;;
  esac
done

MAKE_LDIF="${DS_HOME}/bin/make-ldif"

if [[ ! -f "$MAKE_LDIF" ]]; then
  echo "ERROR: make-ldif not found at ${MAKE_LDIF}"
  echo "  Set --ds-home to your ForgeRock DS installation directory"
  echo "  or export DS_HOME=/path/to/opendj"
  exit 1
fi

if [[ ! -f "$TEMPLATE" ]]; then
  echo "ERROR: Template file not found: ${TEMPLATE}"
  exit 1
fi

mkdir -p "$(dirname "$OUTPUT")"

echo "Generating LDIF data..."
echo "  Template : $TEMPLATE"
echo "  Count    : $COUNT"
echo "  Suffix   : $SUFFIX"
echo "  Output   : $OUTPUT"
echo ""

"$MAKE_LDIF" \
  --templateFile "$TEMPLATE" \
  --numThreads 1 \
  --ldifFile "$OUTPUT"

ENTRY_COUNT=$(grep -c "^dn:" "$OUTPUT" || true)
echo ""
echo "Done! Generated ${ENTRY_COUNT} entries → ${OUTPUT}"
echo "Import with:"
echo "  ldapmodify -H ldaps://localhost:1636 -D 'cn=Directory Manager' -w password -a -f ${OUTPUT}"
