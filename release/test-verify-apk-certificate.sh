#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
pin=64f1401d773dde0a740d04f3eb5f4e15b65af2ba45941b5953e92e71a2994cc4
other=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
check() { printf '%s\n' "$@" | bash verify-apk-certificate.sh "$pin"; }
reject() { if check "$@" >/dev/null 2>&1; then echo "Unexpected acceptance" >&2; exit 1; fi; }
check "Number of signers: 1" "Signer #1 certificate SHA-256 digest: $pin"
check "Number of signers: 1" "V2 Signer: certificate SHA-256 digest: $pin"
check "Number of signers: 1" "V2 Signer: certificate SHA-256 digest: $pin" "V3 Signer: certificate SHA-256 digest: $pin"
reject "Number of signers: 2" "Signer #1 certificate SHA-256 digest: $pin"
reject "Number of signers: 1" "V2 Signer: certificate SHA-256 digest: $other"
reject "Number of signers: 1" "V2 Signer: certificate SHA-256 digest: $pin" "V3 Signer: certificate SHA-256 digest: $other"
reject "Number of signers: 1" "V2 Signer: public key SHA-256 digest: $pin"
reject "V2 Signer: certificate SHA-256 digest: $pin"
reject "Number of signers: 1" "Signer #2 certificate SHA-256 digest: $pin"
echo "APK certificate parser regression tests passed"
