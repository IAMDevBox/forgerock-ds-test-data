#!/bin/bash
# validate-ldif.sh — Quick structural validation of generated LDIF files
# Checks for common make-ldif output issues before import
# Usage: ./scripts/validate-ldif.sh <ldif-file>

set -euo pipefail

LDIF_FILE="${1:-}"

if [[ -z "$LDIF_FILE" ]]; then
  echo "Usage: $0 <ldif-file>"
  exit 1
fi

if [[ ! -f "$LDIF_FILE" ]]; then
  echo "ERROR: File not found: $LDIF_FILE"
  exit 1
fi

echo "Validating: $LDIF_FILE"
echo "─────────────────────────────────────────"

ERRORS=0

# Count total entries
TOTAL_ENTRIES=$(grep -c "^dn:" "$LDIF_FILE" || true)
echo "Total entries: $TOTAL_ENTRIES"

# Check for duplicate DNs
UNIQUE_DNS=$(grep "^dn:" "$LDIF_FILE" | sort -u | wc -l | tr -d ' ')
if [[ "$UNIQUE_DNS" -ne "$TOTAL_ENTRIES" ]]; then
  DUP_COUNT=$((TOTAL_ENTRIES - UNIQUE_DNS))
  echo "ERROR: Found $DUP_COUNT duplicate DNs!"
  grep "^dn:" "$LDIF_FILE" | sort | uniq -d | head -5
  ERRORS=$((ERRORS + 1))
else
  echo "✓ No duplicate DNs"
fi

# Check all entries have objectClass
ENTRIES_WITHOUT_OC=$(awk '
  /^dn:/ { dn=$0; has_oc=0 }
  /^objectClass:/ { has_oc=1 }
  /^$/ { if (dn != "" && !has_oc) print dn; dn="" }
' "$LDIF_FILE" | wc -l | tr -d ' ')

if [[ "$ENTRIES_WITHOUT_OC" -gt 0 ]]; then
  echo "ERROR: $ENTRIES_WITHOUT_OC entries missing objectClass!"
  ERRORS=$((ERRORS + 1))
else
  echo "✓ All entries have objectClass"
fi

# Check for entries without structural objectClass (person, groupOfNames, domain, ou)
INETORGPERSON_COUNT=$(grep -c "objectClass: inetOrgPerson" "$LDIF_FILE" || true)
GROUPOFNAMES_COUNT=$(grep -c "objectClass: groupOfNames" "$LDIF_FILE" || true)
GROUPOFUNIQUE_COUNT=$(grep -c "objectClass: groupOfUniqueNames" "$LDIF_FILE" || true)
OU_COUNT=$(grep -c "objectClass: organizationalUnit" "$LDIF_FILE" || true)
DOMAIN_COUNT=$(grep -c "objectClass: domain" "$LDIF_FILE" || true)

echo "  inetOrgPerson       : $INETORGPERSON_COUNT"
echo "  groupOfNames        : $GROUPOFNAMES_COUNT"
echo "  groupOfUniqueNames  : $GROUPOFUNIQUE_COUNT"
echo "  organizationalUnit  : $OU_COUNT"
echo "  domain              : $DOMAIN_COUNT"

# Check for real-looking email domains (should only be @example.com)
REAL_EMAILS=$(grep "^mail:" "$LDIF_FILE" | grep -v "@example.com\|@corp.example.com\|@svc.example.com" || true)
if [[ -n "$REAL_EMAILS" ]]; then
  echo "WARNING: Found non-example email addresses:"
  echo "$REAL_EMAILS" | head -5
fi

# Check no real company data slipped in
SENSITIVE_PATTERNS=("@gmail.com" "@yahoo.com" "@outlook.com" "ssn:" "creditCard:" "bankAccount:")
for PATTERN in "${SENSITIVE_PATTERNS[@]}"; do
  if grep -qi "$PATTERN" "$LDIF_FILE" 2>/dev/null; then
    echo "WARNING: Possible sensitive data pattern found: $PATTERN"
    ERRORS=$((ERRORS + 1))
  fi
done

echo "─────────────────────────────────────────"
if [[ "$ERRORS" -eq 0 ]]; then
  echo "✓ Validation passed ($TOTAL_ENTRIES entries)"
else
  echo "✗ Validation failed with $ERRORS error(s)"
  exit 1
fi
