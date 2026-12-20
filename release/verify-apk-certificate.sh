#!/usr/bin/env bash
# Read successful apksigner --verbose --print-certs output on stdin.
# Supports legacy numbered signers and scheme-specific labels from newer build tools.
set -euo pipefail
export LC_ALL=C
expected="$1"
[[ "$expected" =~ ^[0-9a-f]{64}$ ]] || { echo "Invalid expected certificate" >&2; exit 1; }
report="$(cat)"
awk -v expected="$expected" '
  /^Number of signers: / {
    counts++
    if ($0 != "Number of signers: 1") bad=1
  }
  /certificate SHA-256 digest: / {
    if ($0 !~ /^(Signer #1|V[0-9]+([.][0-9]+)* Signer( #1)?):? certificate SHA-256 digest: [0-9a-fA-F]+$/) {
      bad=1
      next
    }
    digest=$NF
    if (length(digest)!=64 || tolower(digest)!=expected) bad=1
    matches++
  }
  END {
    if (counts!=1 || matches<1 || bad) {
      print "APK signer count or certificate mismatch; refusing release" > "/dev/stderr"
      exit 1
    }
    print "Verified one APK signer with pinned SHA-256 certificate: " expected
  }' <<<"$report"
