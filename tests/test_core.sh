#!/usr/bin/env bash
set -euo pipefail

DEPLOYKIT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${DEPLOYKIT_ROOT}/tests/harness.sh"
source "${DEPLOYKIT_ROOT}/lib/core.sh"

test_timestamp_iso_format() {
  local ts
  ts=$(timestamp)
  assert_contains "$ts" "T"
  assert_contains "$ts" "Z"
}

test_timestamp_length() {
  local ts
  ts=$(timestamp)
  # 2024-01-01T00:00:00Z = 20 chars
  [[ "${#ts}" -ge 20 ]] || {
    printf "    timestamp too short: '%s'\n" "$ts" >&2
    return 1
  }
}

test_require_cmd_found() {
  assert_exit_zero require_cmd bash
  assert_exit_zero require_cmd ls
}

test_require_cmd_missing() {
  assert_exit_nonzero require_cmd __no_such_cmd_deploykit_test__
}

test_die_exits_nonzero() {
  (die "intentional test failure") && return 1 || return 0
}

test_is_integer_valid() {
  assert_exit_zero is_integer 0
  assert_exit_zero is_integer 42
  assert_exit_zero is_integer 9999
}

test_is_integer_invalid() {
  assert_exit_nonzero is_integer ""
  assert_exit_nonzero is_integer "abc"
  assert_exit_nonzero is_integer "1.5"
  assert_exit_nonzero is_integer "-1"
}

run_test "timestamp has ISO 8601 format" test_timestamp_iso_format
run_test "timestamp has expected length" test_timestamp_length
run_test "require_cmd succeeds for known commands" test_require_cmd_found
run_test "require_cmd fails for unknown command" test_require_cmd_missing
run_test "die exits with non-zero status" test_die_exits_nonzero
run_test "is_integer accepts valid integers" test_is_integer_valid
run_test "is_integer rejects non-integers" test_is_integer_invalid

harness_summary
