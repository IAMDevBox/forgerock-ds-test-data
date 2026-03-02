#!/usr/bin/env python3
"""
validate_ldif.py — Python LDIF validator for make-ldif output
Checks structural integrity, sanitization, and attribute completeness.

Usage:
  python3 tests/validate_ldif.py output/generated.ldif
  python3 tests/validate_ldif.py output/generated.ldif --strict
"""

import sys
import re
import argparse
from pathlib import Path
from collections import defaultdict


def parse_ldif(content: str) -> list[dict]:
    """Parse LDIF content into a list of entry dictionaries."""
    entries = []
    current_entry = defaultdict(list)

    for line in content.splitlines():
        line = line.rstrip()

        if not line:
            if current_entry:
                entries.append(dict(current_entry))
                current_entry = defaultdict(list)
            continue

        if line.startswith('#'):
            continue

        if ':' in line:
            attr, _, value = line.partition(':')
            attr = attr.strip().lower()
            value = value.strip().lstrip()  # Strip leading space after colon
            current_entry[attr].append(value)

    # Don't forget last entry
    if current_entry:
        entries.append(dict(current_entry))

    return entries


def validate(ldif_path: str, strict: bool = False) -> bool:
    """Validate an LDIF file. Returns True if valid."""
    path = Path(ldif_path)
    if not path.exists():
        print(f"ERROR: File not found: {ldif_path}")
        return False

    content = path.read_text(encoding='utf-8')
    entries = parse_ldif(content)

    print(f"Validating: {ldif_path}")
    print(f"Total entries parsed: {len(entries)}")
    print("─" * 50)

    errors = []
    warnings = []

    # Check 1: No duplicate DNs
    dns = [e.get('dn', [''])[0] for e in entries if 'dn' in e]
    unique_dns = set(dns)
    if len(dns) != len(unique_dns):
        duplicates = [dn for dn in unique_dns if dns.count(dn) > 1]
        errors.append(f"Duplicate DNs found: {duplicates[:3]}")

    # Check 2: All entries have objectClass
    missing_oc = [e.get('dn', ['?'])[0] for e in entries
                  if 'dn' in e and 'objectclass' not in e]
    if missing_oc:
        errors.append(f"Entries missing objectClass: {missing_oc[:3]}")

    # Check 3: inetOrgPerson entries must have required attributes
    required_for_inetorgperson = {'uid', 'sn', 'cn'}
    for entry in entries:
        if 'objectclass' in entry:
            ocs = [oc.lower() for oc in entry['objectclass']]
            if 'inetorgperson' in ocs:
                dn = entry.get('dn', ['?'])[0]
                missing = required_for_inetorgperson - set(entry.keys())
                if missing:
                    errors.append(f"inetOrgPerson missing {missing}: {dn}")

    # Check 4: groupOfUniqueNames must have at least one uniqueMember
    for entry in entries:
        if 'objectclass' in entry:
            ocs = [oc.lower() for oc in entry['objectclass']]
            if 'groupofuniquenames' in ocs:
                dn = entry.get('dn', ['?'])[0]
                if 'uniquemember' not in entry:
                    errors.append(f"groupOfUniqueNames missing uniqueMember: {dn}")

    # Check 5: No sensitive email domains
    sensitive_domains = ['@gmail.com', '@yahoo.com', '@outlook.com', '@hotmail.com']
    for entry in entries:
        emails = entry.get('mail', [])
        for email in emails:
            for domain in sensitive_domains:
                if domain in email.lower():
                    warnings.append(f"Non-example email found: {email}")

    # Check 6: No real-looking passwords (not hashed)
    for entry in entries:
        passwords = entry.get('userpassword', [])
        for pw in passwords:
            if pw and not pw.startswith('{') and len(pw) > 0:
                dn = entry.get('dn', ['?'])[0]
                errors.append(f"Plaintext password found in entry: {dn}")

    # Summary statistics
    oc_counts = defaultdict(int)
    for entry in entries:
        for oc in entry.get('objectclass', []):
            oc_counts[oc.lower()] += 1

    print(f"Object class breakdown:")
    for oc, count in sorted(oc_counts.items(), key=lambda x: -x[1]):
        print(f"  {oc:<30} {count:>8}")

    print()

    # Report warnings
    for warning in warnings:
        print(f"⚠ WARNING: {warning}")

    # Report errors
    for error in errors:
        print(f"✗ ERROR: {error}")

    if strict and warnings:
        errors.extend([f"[strict] {w}" for w in warnings])

    print("─" * 50)
    if errors:
        print(f"✗ Validation FAILED — {len(errors)} error(s), {len(warnings)} warning(s)")
        return False
    else:
        print(f"✓ Validation PASSED — {len(entries)} entries, {len(warnings)} warning(s)")
        return True


def main():
    parser = argparse.ArgumentParser(
        description="Validate make-ldif output LDIF files"
    )
    parser.add_argument("ldif_file", help="Path to the LDIF file to validate")
    parser.add_argument("--strict", action="store_true",
                        help="Treat warnings as errors")
    args = parser.parse_args()

    success = validate(args.ldif_file, strict=args.strict)
    sys.exit(0 if success else 1)


if __name__ == "__main__":
    main()
