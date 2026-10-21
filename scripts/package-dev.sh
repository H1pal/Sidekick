#!/usr/bin/env bash
# Minimal development-only adaptation of macos-spm-app-packaging's package_app.sh.
set -euo pipefail
SIDEKICK_ROOT=$(cd "$(dirname "$0")/.." && pwd)
SIDEKICK_PACKAGE="$SIDEKICK_ROOT/apps/macos"
SIDEKICK_BUILD_PATH=${SIDEKICK_BUILD_PATH:-"$SIDEKICK_PACKAGE/.build"}
swift build --package-path "$SIDEKICK_PACKAGE" --scratch-path "$SIDEKICK_BUILD_PATH" \
  --product SidekickApp
SIDEKICK_BIN=$(swift build --package-path "$SIDEKICK_PACKAGE" \
  --scratch-path "$SIDEKICK_BUILD_PATH" --show-bin-path)
SIDEKICK_APP="$SIDEKICK_ROOT/build/Sidekick Dev.app"
mkdir -p "$SIDEKICK_APP/Contents/MacOS"
cp "$SIDEKICK_BIN/SidekickApp" "$SIDEKICK_APP/Contents/MacOS/SidekickApp"
cp "$SIDEKICK_PACKAGE/Support/Info.plist" "$SIDEKICK_APP/Contents/Info.plist"
codesign --force --sign - "$SIDEKICK_APP"
codesign --verify --strict "$SIDEKICK_APP"
printf '개발용 앱 생성: %s\n' "$SIDEKICK_APP"
