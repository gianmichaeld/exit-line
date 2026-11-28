#!/usr/bin/env bash
# Build a debug APK (ARM for phones + x86_64 for the emulator).
# Override settings for one build: COMPLEXITY=2.0 DENSITY=0.8 ./build-android.sh emu
# Usage: ./build-android.sh          -> build only
#        ./build-android.sh install  -> build, install and launch on the connected device/emulator
#        ./build-android.sh emu      -> start the emulator if needed, then build + install + launch
set -euo pipefail
cd "$(dirname "$0")"
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Android/Sdk}"
PKG=io.github.johnmichaled.lineofsight
AVD=arrowout_pixel

if [[ "${1:-}" == "emu" ]]; then
  if ! adb devices | grep -q '^emulator-'; then
    echo "Starting emulator $AVD..."
    nohup "$ANDROID_HOME/emulator/emulator" -avd "$AVD" -no-snapshot-save -no-boot-anim \
      > "$HOME/.android/emulator-$AVD.log" 2>&1 &
  fi
fi

SETTINGS=()
if [[ -n "${COMPLEXITY:-}" || -n "${DENSITY:-}" ]]; then
  mkdir -p .internal
  {
    echo "[lineofsight]"
    if [[ -n "${COMPLEXITY:-}" ]]; then echo "complexity = $COMPLEXITY"; fi
    if [[ -n "${DENSITY:-}" ]]; then echo "density = $DENSITY"; fi
  } > .internal/overrides.ini
  SETTINGS=(--settings .internal/overrides.ini)
  cat .internal/overrides.ini
fi

rm -rf bundle # so the APK found below is always this build's
bob --archive --platform armv7-android "${SETTINGS[@]}" \
    --architectures armv7-android,arm64-android,x86_64-android \
    --bundle-format apk --variant debug --bundle-output bundle \
    resolve distclean build bundle
APK=$(find bundle -name '*.apk' | head -1)
echo "Built: $APK"

if [[ "${1:-}" == "install" || "${1:-}" == "emu" ]]; then
  adb wait-for-device
  until [[ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == 1 ]]; do sleep 2; done
  adb install -r "$APK"
  adb shell am start -n "$PKG/com.dynamo.android.DefoldActivity"
  echo "Logs: adb logcat -s defold"
fi
