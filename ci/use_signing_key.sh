#!/usr/bin/env bash
# Signs the release build with your own key: writes android/key.properties and
# android/app/upload-keystore.jks from the signing secrets (android/app/build.gradle.kts
# reads key.properties). Without KEYSTORE_BASE64 it does nothing and the build gets a test key.
#
#   KEYSTORE_BASE64=... KEYSTORE_PASSWORD=... [KEY_ALIAS=upload] [KEY_PASSWORD=...] \
#     bash ci/use_signing_key.sh rider_app/android
set -euo pipefail
android_dir=${1:?usage: use_signing_key.sh <app folder>/android}
summary=${GITHUB_STEP_SUMMARY:-/dev/null}

if [ -z "${KEYSTORE_BASE64:-}" ]; then
  echo "No ANDROID_KEYSTORE_BASE64 secret: signed with a test key that changes with every build." | tee -a "$summary"
  exit 0
fi
cd "$android_dir"
grep -q "key.properties" app/build.gradle* || { echo "::error::app/build.gradle does not read key.properties"; exit 1; }

trim() { printf '%s' "$1" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//'; }
esc() { printf '%s' "$1" | sed 's/\\/\\\\/g'; }   # a backslash is an escape in .properties files

store_pw=$(trim "${KEYSTORE_PASSWORD:-}")
[ -n "$store_pw" ] || { echo "::error::The ANDROID_KEYSTORE_PASSWORD secret is missing"; exit 1; }
key_pw=$(trim "${KEY_PASSWORD:-}"); key_pw=${key_pw:-$store_pw}
alias=$(trim "${KEY_ALIAS:-}"); alias=${alias:-upload}

# the secret may be pasted with line breaks or spaces
if ! printf '%s' "$KEYSTORE_BASE64" | tr -d '[:space:]' | base64 -d > app/upload-keystore.jks 2>/dev/null; then
  echo "::error::ANDROID_KEYSTORE_BASE64 is not the keystore as base64 text"; exit 1
fi
{
  echo "storePassword=$(esc "$store_pw")"
  echo "keyPassword=$(esc "$key_pw")"
  echo "keyAlias=$(esc "$alias")"
  echo "storeFile=upload-keystore.jks"
} > key.properties

# a wrong password or alias fails here with a clear message, not deep in the Gradle output
if command -v keytool > /dev/null; then
  export SIGNING_STORE_PW="$store_pw"
  if ! out=$(keytool -list -keystore app/upload-keystore.jks -storepass:env SIGNING_STORE_PW -alias "$alias" 2>&1); then
    echo "::error::The keystore did not open with ANDROID_KEYSTORE_PASSWORD and alias '$alias': $(printf '%s' "$out" | grep -v JAVA_TOOL_OPTIONS | tail -n 1)"
    exit 1
  fi
  sha=$(printf '%s\n' "$out" | grep -o 'SHA-256): [0-9A-F:]*' | cut -d' ' -f2)
  echo "Signed with the repository's own key (alias $alias, SHA-256 $sha)." | tee -a "$summary"
else
  echo "Signed with the repository's own key (alias $alias)." | tee -a "$summary"
fi
