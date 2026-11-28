#!/usr/bin/env bash
# Build a signed release APK (ARM phones only) into dist/.
#
# Usage: ./build-release.sh
#
# Version comes from game.project: [project] version and [android] version_code.
# Bump version_code for every release, or Android/Obtainium won't update.
#
# Signing key (never commit it; back it up, or you can't ship updates):
#   EXITLINE_KEYSTORE       default ~/.config/exitline/release.keystore
#   EXITLINE_KEYSTORE_PASS  file holding the password, default <keystore>.pass
#   EXITLINE_KEY_ALIAS      default exitline
set -euo pipefail
cd "$(dirname "$0")"

KEYSTORE="${EXITLINE_KEYSTORE:-$HOME/.config/exitline/release.keystore}"
KEYPASS="${EXITLINE_KEYSTORE_PASS:-$KEYSTORE.pass}"
ALIAS="${EXITLINE_KEY_ALIAS:-exitline}"
if [[ ! -f "$KEYSTORE" || ! -f "$KEYPASS" ]]; then
  echo "Release keystore not found: $KEYSTORE (+ .pass)" >&2
  exit 1
fi

VERSION=$(sed -n 's/^version = //p' game.project | head -1)
CODE=$(sed -n 's/^version_code = //p' game.project | head -1)
echo "Building Exit Line $VERSION (version code $CODE)"

if [[ -n "$(git status --porcelain 2>/dev/null)" ]]; then
  echo "Warning: uncommitted changes; this build won't match a commit." >&2
fi

rm -rf bundle-release
bob --archive --platform armv7-android \
    --architectures armv7-android,arm64-android \
    --bundle-format apk --variant release --strip-executable \
    --keystore "$KEYSTORE" --keystore-pass "$KEYPASS" --keystore-alias "$ALIAS" \
    --bundle-output bundle-release \
    resolve distclean build bundle

mkdir -p dist
OUT="dist/ExitLine-$VERSION.apk"
cp "$(find bundle-release -name '*.apk' | head -1)" "$OUT"

APKSIGNER=$(ls -d "${ANDROID_HOME:-$HOME/Android/Sdk}"/build-tools/*/apksigner 2>/dev/null | sort -V | tail -1 || true)
if [[ -n "$APKSIGNER" ]]; then
  # apksigner needs java; fall back to the JDK bundled with the Defold editor.
  command -v java >/dev/null || export PATH="$(ls -d "$HOME"/.local/opt/Defold/packages/jdk-*/bin | tail -1):$PATH"
  "$APKSIGNER" verify --print-certs "$OUT" 2>/dev/null | grep -E 'Signer: certificate (DN|SHA-256 digest)' || true
fi
sha256sum "$OUT" | tee "$OUT.sha256"
ls -la "$OUT"
