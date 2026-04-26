#!/bin/bash
# Quality check script for Octopus OCaml project
# Runs build, tests, and format check. Outputs machine-parseable results.
# Usage: ./scripts/quality_check.sh

set -e

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

echo "{"
echo '  "steps": ['

# Step 1: Build
BUILD_STATUS="ok"
BUILD_OUTPUT=""
if ! BUILD_OUTPUT=$(dune build 2>&1); then
  BUILD_STATUS="failed"
fi
echo '    {'
echo '      "step": "build",'
echo "      \"status\": \"$BUILD_STATUS\","
echo '      "output": '
if [ "$BUILD_STATUS" = "failed" ]; then
  echo "\"$(echo "$BUILD_OUTPUT" | sed 's/"/\\"/g' | tr '\n' ' ')\""
else
  echo '"Build successful"'
fi
echo '    },'

# Step 2: Test
TEST_STATUS="ok"
TEST_OUTPUT=""
if ! TEST_OUTPUT=$(dune test 2>&1); then
  TEST_STATUS="failed"
fi
echo '    {'
echo '      "step": "test",'
echo "      \"status\": \"$TEST_STATUS\","
echo '      "output": '
if [ "$TEST_STATUS" = "failed" ]; then
  echo "\"$(echo "$TEST_OUTPUT" | sed 's/"/\\"/g' | tr '\n' ' ')\""
else
  echo '"All tests passed"'
fi
echo '    },'

# Step 3: Format check
FMT_STATUS="ok"
FMT_OUTPUT=""
if ! FMT_OUTPUT=$(dune build @fmt 2>&1); then
  FMT_STATUS="failed"
fi
echo '    {'
echo '      "step": "format",'
echo "      \"status\": \"$FMT_STATUS\","
echo '      "output": '
if [ "$FMT_STATUS" = "failed" ]; then
  echo "\"$(echo "$FMT_OUTPUT" | sed 's/"/\\"/g' | tr '\n' ' ')\""
else
  echo '"Formatting OK"'
fi
echo '    }'

echo '  ],'

# Overall status
if [ "$BUILD_STATUS" = "ok" ] && [ "$TEST_STATUS" = "ok" ] && [ "$FMT_STATUS" = "ok" ]; then
  echo '  "overall": "pass"'
else
  echo '  "overall": "fail"'
fi

echo "}"
