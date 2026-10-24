#!/usr/bin/env bash
set -euo pipefail
SIDEKICK_ROOT=$(cd "$(dirname "$0")/.." && pwd)
SIDEKICK_PACKAGE="$SIDEKICK_ROOT/apps/macos"
SIDEKICK_BUILD_PATH=${SIDEKICK_BUILD_PATH:-"$SIDEKICK_PACKAGE/.build"}
xcrun swift-format lint --strict --recursive \
  "$SIDEKICK_PACKAGE/Sources" "$SIDEKICK_PACKAGE/Tests" "$SIDEKICK_PACKAGE/Package.swift"
# Keep every product in SwiftPM's normal invocation. Listing does not merge
# per-product files, so collect discovery on stdout. Execution does merge them.
# A fresh directory prevents a prior successful run from supplying stale evidence.
mkdir -p "$SIDEKICK_BUILD_PATH/sidekick-test-results"
SIDEKICK_TEST_RESULTS=$(mktemp -d "$SIDEKICK_BUILD_PATH/sidekick-test-results/run.XXXXXX")
SIDEKICK_DISCOVERY="$SIDEKICK_TEST_RESULTS/discovery.log"
SIDEKICK_EVENTS="$SIDEKICK_TEST_RESULTS/events.jsonl"
SIDEKICK_RUN_LOG="$SIDEKICK_TEST_RESULTS/run.log"
if swift test --package-path "$SIDEKICK_PACKAGE" --scratch-path "$SIDEKICK_BUILD_PATH" \
    --event-stream-output-path /dev/stdout --event-stream-version 0 list \
    > "$SIDEKICK_DISCOVERY" 2>&1; then
  :
else
  SIDEKICK_TEST_STATUS=$?
  cat "$SIDEKICK_DISCOVERY"
  exit "$SIDEKICK_TEST_STATUS"
fi
if swift test --package-path "$SIDEKICK_PACKAGE" --scratch-path "$SIDEKICK_BUILD_PATH" \
    --skip-build --event-stream-output-path "$SIDEKICK_EVENTS" --event-stream-version 0 \
    > "$SIDEKICK_RUN_LOG" 2>&1; then
  if ! python3 "$SIDEKICK_ROOT/scripts/verify-swift-tests.py" \
      "$SIDEKICK_DISCOVERY" "$SIDEKICK_EVENTS" "$SIDEKICK_TEST_RESULTS/completion.json"; then
    cat "$SIDEKICK_RUN_LOG"
    # Preserve the actual ABI records in CI failure logs for toolchain diagnosis.
    cat "$SIDEKICK_DISCOVERY"
    if [[ -f "$SIDEKICK_EVENTS" ]]; then cat "$SIDEKICK_EVENTS"; fi
    exit 1
  fi
else
  SIDEKICK_TEST_STATUS=$?
  cat "$SIDEKICK_RUN_LOG"
  exit "$SIDEKICK_TEST_STATUS"
fi
cat "$SIDEKICK_RUN_LOG"
swift build --package-path "$SIDEKICK_PACKAGE" --scratch-path "$SIDEKICK_BUILD_PATH" \
  --product SidekickApp
