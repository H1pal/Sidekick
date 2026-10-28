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
mkdir -p "$SIDEKICK_APP/Contents/MacOS" "$SIDEKICK_APP/Contents/Resources"
cp "$SIDEKICK_BIN/SidekickApp" "$SIDEKICK_APP/Contents/MacOS/SidekickApp"
cp "$SIDEKICK_PACKAGE/Support/Info.plist" "$SIDEKICK_APP/Contents/Info.plist"
cp "$SIDEKICK_ROOT/THIRD_PARTY_NOTICES.md" "$SIDEKICK_APP/Contents/Resources/THIRD_PARTY_NOTICES.md"
cp "$SIDEKICK_ROOT/LICENSE" "$SIDEKICK_APP/Contents/Resources/LICENSE"
# SwiftNIO carries its file-timestamp privacy declaration as a SwiftPM resource.
SIDEKICK_NIO_RESOURCES="$SIDEKICK_BIN/swift-nio_NIOPosix.bundle"
test -d "$SIDEKICK_NIO_RESOURCES"
cp -R "$SIDEKICK_NIO_RESOURCES" "$SIDEKICK_APP/Contents/Resources/"
codesign --force --sign - "$SIDEKICK_APP"
codesign --verify --strict "$SIDEKICK_APP"
printf '개발용 앱 생성: %s\n' "$SIDEKICK_APP"
