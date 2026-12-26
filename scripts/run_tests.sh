#!/usr/bin/env bash
# Lance chaque classe de tests dans son processus, en parallèle, avec un délai
# maximum : un test bloqué est nommé au lieu de geler toute la suite.
set -uo pipefail
cd "$(dirname "$0")/.."

LIMIT="${TEST_TIMEOUT:-90}"
LOGS="$(mktemp -d)"
swift build --build-tests >"$LOGS/build.log" 2>&1 || { tail -40 "$LOGS/build.log"; exit 1; }
BUNDLE="$(ls -d "$(swift build --show-bin-path)"/*.xctest | head -1)"
CLASSES="$(sed -nE 's/^(final )?class ([A-Za-z]+): XCTestCase.*/\2/p' Tests/LampControlTests/*.swift)"

declare -a NAMES=() PIDS=()
for class in $CLASSES; do
  perl -e 'alarm shift; exec @ARGV' "$LIMIT" \
    xcrun xctest -XCTest "LampControlTests.$class" "$BUNDLE" >"$LOGS/$class.log" 2>&1 &
  NAMES+=("$class"); PIDS+=("$!")
done

FAILED=0
for i in "${!PIDS[@]}"; do
  class="${NAMES[$i]}"
  if wait "${PIDS[$i]}" && grep -q "Executed [1-9]" "$LOGS/$class.log"; then
    echo "ok     $class : $(grep -m1 -oE 'Executed .*' "$LOGS/$class.log")"
  else
    FAILED=1
    echo "ÉCHEC  $class"
    tail -60 "$LOGS/$class.log"
  fi
done
exit "$FAILED"
