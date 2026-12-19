#!/usr/bin/env bash
set -euo pipefail
umask 077
REPO=TGffxi/vana-client
BRANCH=android
ALIAS=vana-client
DIR="$HOME/.config/vana-client-android/tgffxi"
KEY="$DIR/release.p12"
PASS="$DIR/password"
REQUEST=android/release-request.txt
die() { printf 'STOPP: %s\n' "$*" >&2; exit 1; }
if ! command -v gh >/dev/null || ! command -v keytool >/dev/null || ! command -v openssl >/dev/null; then
  command -v pkg >/dev/null || die "Bitte GitHub CLI (gh), Java JDK und OpenSSL installieren."
  pkg install -y gh openssl
  if ! command -v keytool >/dev/null; then
    for jdk in openjdk-21 openjdk-17; do
      if apt-cache show "$jdk" >/dev/null 2>&1; then pkg install -y "$jdk"; break; fi
    done
  fi
fi
command -v gh >/dev/null && command -v keytool >/dev/null && command -v openssl >/dev/null || die "Abhaengigkeiten fehlen."
if ! gh auth status --hostname github.com >/dev/null 2>&1; then
  gh auth login --hostname github.com --web --git-protocol https
fi
[[ "$(gh api "repos/$REPO" --jq '.permissions.admin')" == true ]] || die "GitHub-Konto benoetigt Adminrechte fuer $REPO."
version="$(gh api "repos/$REPO/contents/android/release-version.txt?ref=$BRANCH" --jq .content | base64 -d | tr -d '\r\n')"
[[ "$version" =~ ^[0-9]{1,3}\.[0-9]{1,2}\.[0-9]{1,2}$ ]] || die "Ungueltige Release-Version."
if gh release view "android-v$version" --repo "$REPO" >/dev/null 2>&1; then
  echo "Release $version existiert bereits: https://github.com/$REPO/releases/tag/android-v$version"; exit 0
fi
names="$(gh secret list --repo "$REPO" --json name --jq '.[].name')"
request_sha="$(gh api "repos/$REPO/contents/android?ref=$BRANCH" --jq '.[] | select(.name=="release-request.txt") | .sha')"
pinned=""
if [[ -n "$request_sha" ]]; then
  pinned="$(gh api "repos/$REPO/contents/$REQUEST?ref=$BRANCH" --jq .content | base64 -d | sed -n 's/^certificate_sha256=//p')"
  [[ "$pinned" =~ ^[0-9a-f]{64}$ ]] || die "Vorhandener Zertifikat-Pin ungueltig."
fi
if gh api "repos/$REPO/contents/android?ref=$BRANCH" --jq '.[].name' | grep -Fx 'release-certificate.sha256' >/dev/null; then
  permanent="$(gh api "repos/$REPO/contents/android/release-certificate.sha256?ref=$BRANCH" --jq .content | base64 -d | tr -d '\r\n')"
  [[ "$permanent" =~ ^[0-9a-f]{64}$ ]] || die "Permanenter Zertifikat-Pin ungueltig."
  [[ -z "$pinned" || "$pinned" == "$permanent" ]] || die "Release-Anfrage stimmt nicht mit permanentem Pin ueberein."
  pinned="$permanent"
fi
mkdir -p "$DIR"; chmod 700 "$DIR"
if [[ ! -e "$KEY" && ! -e "$PASS" ]]; then
  if [[ -n "$pinned" ]] || grep -q '^VANA_ANDROID_' <<<"$names"; then
    die "Signierungsdaten existieren bereits auf GitHub. Urspruenglichen Schluessel wiederherstellen."
  fi
  printf '%s' "$(openssl rand -hex 32)" > "$PASS"
  export VANA_LOCAL_PASS="$(cat "$PASS")"
  keytool -genkeypair -storetype PKCS12 -keystore "$KEY" -alias "$ALIAS" -keyalg RSA -keysize 3072 -validity 10000 -dname "CN=TGffxi VanaClient Android,O=TGffxi" -storepass:env VANA_LOCAL_PASS -keypass:env VANA_LOCAL_PASS
elif [[ ! -f "$KEY" || ! -f "$PASS" ]]; then
  die "Lokales Schluessel-Backup unvollstaendig. Keine automatische Schluesselrotation."
fi
chmod 600 "$KEY" "$PASS"
export VANA_LOCAL_PASS="$(cat "$PASS")"
cert="$(keytool -exportcert -storetype PKCS12 -keystore "$KEY" -alias "$ALIAS" -storepass:env VANA_LOCAL_PASS | sha256sum | cut -d' ' -f1)"
unset VANA_LOCAL_PASS
[[ "$cert" =~ ^[0-9a-f]{64}$ ]] || die "Zertifikat konnte nicht gelesen werden."
[[ -z "$pinned" || "$pinned" == "$cert" ]] || die "Signatur stimmt nicht mit bisherigem Schluessel ueberein."
echo "Permanentes Signaturzertifikat: $cert"
base64 "$KEY" | tr -d '\n' | gh secret set VANA_ANDROID_KEYSTORE_BASE64 --repo "$REPO"
gh secret set VANA_ANDROID_KEYSTORE_PASSWORD --repo "$REPO" < "$PASS"
gh secret set VANA_ANDROID_KEY_PASSWORD --repo "$REPO" < "$PASS"
printf '%s' "$ALIAS" | gh secret set VANA_ANDROID_KEY_ALIAS --repo "$REPO"
echo "Signierung eingerichtet. Schluessel und Passwort privat sichern: $DIR"
payload="$(printf 'certificate_sha256=%s\nrequest=%s-%s\n' "$cert" "$(date -u +%Y%m%dT%H%M%SZ)" "$(openssl rand -hex 8)" | base64 | tr -d '\n')"
args=(--method PUT "repos/$REPO/contents/$REQUEST" -f "message=Build signed Android release $version" -f "content=$payload" -f "branch=$BRANCH")
if [[ -n "$request_sha" ]]; then args+=(-f "sha=$request_sha"); fi
commit="$(gh api "${args[@]}" --jq .commit.sha)"
echo "Release $version angefordert: $commit"
echo "https://github.com/$REPO/actions/workflows/android.yml"
echo "https://github.com/$REPO/releases"
