#!/bin/bash
# Every check of the app: the sentences in commands/cases.json, then the unit tests. Works without Xcode.
set -euo pipefail
cd "$(dirname "$0")/.."

swift run -c release BrainCheck

# With only the Command Line Tools, swift test can't find Swift Testing, or its runner, by itself.
flags=()
tools=/Library/Developer/CommandLineTools
if [ "$(xcode-select -p)" = "$tools" ]; then
  lib="$tools/Library/Developer"
  flags=(-Xswiftc "-F$lib/Frameworks" -Xlinker "-F$lib/Frameworks"
         -Xlinker -rpath -Xlinker "$lib/Frameworks" -Xlinker -rpath -Xlinker "$lib/usr/lib")
fi
log="$(mktemp)"
export PILOT_DATA_DIR="$(mktemp -d)"   # never the real logs and settings
trap 'rm -rf "$log" "$PILOT_DATA_DIR"' EXIT
swift test ${flags[@]+"${flags[@]}"} 2>&1 | tee "$log"
# When it can't find them, swift test runs nothing and still succeeds.
grep -q "Test run with [1-9]" "$log" || { echo "No unit tests ran"; exit 1; }
