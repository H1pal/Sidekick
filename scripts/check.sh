#!/usr/bin/env bash
set -euo pipefail
SIDEKICK_ROOT=$(cd "$(dirname "$0")/.." && pwd)
SIDEKICK_PACKAGE="$SIDEKICK_ROOT/apps/macos"
SIDEKICK_BUILD_PATH=${SIDEKICK_BUILD_PATH:-"$SIDEKICK_PACKAGE/.build"}
xcrun swift-format lint --strict --recursive \
  "$SIDEKICK_PACKAGE/Sources" "$SIDEKICK_PACKAGE/Tests" "$SIDEKICK_PACKAGE/Package.swift"
swift test --package-path "$SIDEKICK_PACKAGE" --scratch-path "$SIDEKICK_BUILD_PATH"
swift build --package-path "$SIDEKICK_PACKAGE" --scratch-path "$SIDEKICK_BUILD_PATH" \
  --product SidekickApp
