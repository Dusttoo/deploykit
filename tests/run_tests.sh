#!/usr/bin/env bash
set -euo pipefail

DEPLOYKIT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

_overall_fail=0

echo "deploykit test suite"
echo "===================="

for test_file in "${DEPLOYKIT_ROOT}/tests"/test_*.sh; do
  [[ -f "$test_file" ]] || continue
  name="$(basename "$test_file")"
  echo ""
  echo "--- $name ---"

  if bash "$test_file"; then
    : # file-level harness_summary already printed results
  else
    _overall_fail=1
  fi
done

echo ""
echo "===================="
if (( _overall_fail == 0 )); then
  printf "\033[0;32mAll test files passed\033[0m\n"
  exit 0
else
  printf "\033[0;31mOne or more test files failed\033[0m\n"
  exit 1
fi
