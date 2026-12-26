#!/usr/bin/env bash
# Lance chaque classe de tests dans son processus, en parallèle. Au-delà du délai,
# la pile du test bloqué est affichée au lieu de geler toute la suite.
set -uo pipefail
cd "$(dirname "$0")/.."

LIMIT="${TEST_TIMEOUT:-60}"
LOGS="$(mktemp -d)"
swift build --build-tests >"$LOGS/build.log" 2>&1 || { grep -E "error:" "$LOGS/build.log" || tail -40 "$LOGS/build.log"; exit 1; }
BUNDLE="$(ls -d "$(swift build --show-bin-path)"/*.xctest | head -1)"
CLASSES="$(sed -nE 's/^(final )?class ([A-Za-z]+): XCTestCase.*/\2/p' Tests/LampControlTests/*.swift)"

run_class() {
  xcrun xctest -XCTest "LampControlTests.$1" "$BUNDLE" >"$LOGS/$1.log" 2>&1 &
  local pid=$! waited=0
  while kill -0 "$pid" 2>/dev/null; do
    if [ "$waited" -ge "$LIMIT" ]; then
      echo "Bloqué après ${LIMIT}s" >>"$LOGS/$1.log"
      sample "$pid" 1 -mayDie 2>/dev/null | sed -n '/Call graph/,/Total number/p' | head -120 >>"$LOGS/$1.log"
      kill -9 "$pid"
      return 1
    fi
    sleep 1; waited=$((waited + 1))
  done
  wait "$pid" && grep -q "Executed [1-9]" "$LOGS/$1.log"
}

NAMES=(); PIDS=()
for class in $CLASSES; do
  run_class "$class" & NAMES+=("$class"); PIDS+=("$!")
done

FAILED=0
for i in "${!PIDS[@]}"; do
  class="${NAMES[$i]}"
  if wait "${PIDS[$i]}"; then
    echo "ok     $class : $(grep -m1 -oE 'Executed .*' "$LOGS/$class.log")"
  else
    FAILED=1
    echo "ÉCHEC  $class"
    tail -150 "$LOGS/$class.log"
  fi
done
exit "$FAILED"
