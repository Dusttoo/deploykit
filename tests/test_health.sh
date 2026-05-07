#!/usr/bin/env bash
set -euo pipefail

DEPLOYKIT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${DEPLOYKIT_ROOT}/tests/harness.sh"
source "${DEPLOYKIT_ROOT}/lib/core.sh"
source "${DEPLOYKIT_ROOT}/lib/health.sh"

# Port 19999 is chosen because it is almost certainly not listening
_DEAD_HOST="127.0.0.1"
_DEAD_PORT="19999"
_DEAD_URL="http://127.0.0.1:19999/health"

test_http_fails_on_unreachable() {
  HEALTH_TIMEOUT=1 HEALTH_RETRIES=1 HEALTH_RETRY_DELAY=0
  local result=0
  health_wait http "$_DEAD_URL" || result=$?
  [[ "$result" -ne 0 ]] || {
    echo "    expected health_wait to return non-zero for unreachable host" >&2
    return 1
  }
}

test_tcp_fails_on_unreachable() {
  HEALTH_TIMEOUT=1 HEALTH_RETRIES=1 HEALTH_RETRY_DELAY=0
  local result=0
  health_wait tcp "$_DEAD_HOST" "$_DEAD_PORT" || result=$?
  [[ "$result" -ne 0 ]] || {
    echo "    expected health_wait to return non-zero for unreachable port" >&2
    return 1
  }
}

test_unknown_type_fails() {
  local result=0
  (
    HEALTH_RETRIES=1
    health_wait bogustype "example.com"
  ) || result=$?
  [[ "$result" -ne 0 ]] || {
    echo "    expected non-zero exit for unknown check type" >&2
    return 1
  }
}

test_retries_exact_count() {
  local count_file
  count_file=$(mktemp)
  echo 0 > "$count_file"

  # Override health_check_http in this subshell to count invocations
  health_check_http() {
    local n
    n=$(< "$count_file")
    echo $(( n + 1 )) > "$count_file"
    return 1
  }
  export -f health_check_http

  HEALTH_RETRIES=3 HEALTH_RETRY_DELAY=0
  health_wait http "http://example.com" || true

  local count
  count=$(< "$count_file")
  rm -f "$count_file"
  assert_eq "$count" "3" "expected exactly HEALTH_RETRIES=3 attempts"
}

test_http_check_returns_true_on_200() {
  # Stub curl to return 200
  curl() { printf '200'; return 0; }
  export -f curl

  assert_exit_zero health_check_http "http://example.com" "200"
}

test_http_check_returns_false_on_status_mismatch() {
  curl() { printf '404'; return 0; }
  export -f curl

  local result=0
  health_check_http "http://example.com" "200" || result=$?
  [[ "$result" -ne 0 ]] || {
    echo "    expected non-zero when status != expected" >&2
    return 1
  }
}

run_test "HTTP check fails on unreachable host" test_http_fails_on_unreachable
run_test "TCP check fails on unreachable port" test_tcp_fails_on_unreachable
run_test "Unknown check type exits non-zero" test_unknown_type_fails
run_test "health_wait retries exactly HEALTH_RETRIES times" test_retries_exact_count
run_test "HTTP check passes on expected status code" test_http_check_returns_true_on_200
run_test "HTTP check fails on unexpected status code" test_http_check_returns_false_on_status_mismatch

harness_summary
