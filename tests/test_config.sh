#!/usr/bin/env bash
set -euo pipefail

DEPLOYKIT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${DEPLOYKIT_ROOT}/tests/harness.sh"
source "${DEPLOYKIT_ROOT}/lib/core.sh"

_tmp_config_dir=""

_setup() {
  _tmp_config_dir=$(mktemp -d)
  cat > "${_tmp_config_dir}/staging.env" <<'EOF'
APP_NAME=myapp
APP_PORT=8080
APP_ENV=staging
EOF
  cat > "${_tmp_config_dir}/broken.env" <<'EOF'
THIS IS NOT VALID BASH ===
EOF
}

_teardown() {
  [[ -n "$_tmp_config_dir" ]] && rm -rf "$_tmp_config_dir"
}

test_config_load_sets_vars() {
  _setup
  CONFIG_DIR="$_tmp_config_dir"
  source "${DEPLOYKIT_ROOT}/lib/config.sh"
  config_load "staging"
  assert_eq "$APP_NAME" "myapp"
  assert_eq "$APP_PORT" "8080"
  assert_eq "$APP_ENV"  "staging"
  _teardown
}

test_config_load_missing_file_fails() {
  _setup
  local result=0
  (
    CONFIG_DIR="$_tmp_config_dir"
    source "${DEPLOYKIT_ROOT}/lib/config.sh"
    config_load "nonexistent"
  ) || result=$?
  _teardown
  [[ "$result" -ne 0 ]] || {
    echo "    expected non-zero exit for missing config" >&2
    return 1
  }
}

test_config_validate_passes_when_set() {
  _setup
  CONFIG_DIR="$_tmp_config_dir"
  source "${DEPLOYKIT_ROOT}/lib/config.sh"
  config_load "staging"
  assert_exit_zero config_validate APP_NAME APP_PORT
  _teardown
}

test_config_validate_fails_when_missing() {
  local result=0
  (
    source "${DEPLOYKIT_ROOT}/lib/config.sh"
    config_validate __DK_DEFINITELY_UNSET__
  ) || result=$?
  [[ "$result" -ne 0 ]] || {
    echo "    expected non-zero exit for missing var" >&2
    return 1
  }
}

test_config_get_returns_value() {
  _setup
  CONFIG_DIR="$_tmp_config_dir"
  source "${DEPLOYKIT_ROOT}/lib/config.sh"
  config_load "staging"
  local val
  val=$(config_get APP_NAME)
  assert_eq "$val" "myapp"
  _teardown
}

test_config_get_returns_default() {
  source "${DEPLOYKIT_ROOT}/lib/config.sh"
  local val
  val=$(config_get __DK_UNSET_VAR__ "fallback")
  assert_eq "$val" "fallback"
}

run_test "config_load sets variables from file" test_config_load_sets_vars
run_test "config_load fails on missing file" test_config_load_missing_file_fails
run_test "config_validate passes when vars are set" test_config_validate_passes_when_set
run_test "config_validate fails when var is missing" test_config_validate_fails_when_missing
run_test "config_get returns variable value" test_config_get_returns_value
run_test "config_get returns default for unset var" test_config_get_returns_default

harness_summary
