#!/usr/bin/env bash
set -euo pipefail

DEPLOYKIT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${DEPLOYKIT_ROOT}/tests/harness.sh"
source "${DEPLOYKIT_ROOT}/lib/core.sh"

_tmp_dir=""

_setup() {
  _tmp_dir=$(mktemp -d)
  VAULT_DIR="${_tmp_dir}/vault"
  ROTATE_SLOT_DIR="${_tmp_dir}/slots"
  AUDIT_LOG="${_tmp_dir}/audit.log"
  AUDIT_CHECKSUM="${_tmp_dir}/audit.sha256"
  export VAULT_PASS="rotate-test-pass"
  source "${DEPLOYKIT_ROOT}/lib/secrets.sh"
  source "${DEPLOYKIT_ROOT}/lib/audit.sh"
  source "${DEPLOYKIT_ROOT}/lib/rotate.sh"
}

_teardown() {
  [[ -n "$_tmp_dir" ]] && rm -rf "$_tmp_dir"
  unset VAULT_PASS
}

test_rotate_promote_sets_secret() {
  _setup
  rotate_promote API_KEY "new-value-123"
  local val
  val=$(secret_get API_KEY)
  assert_eq "$val" "new-value-123"
  _teardown
}

test_rotate_promote_creates_current_slot() {
  _setup
  rotate_promote TOKEN "tok-abc"
  assert_file_exists "${ROTATE_SLOT_DIR}/current"
  _teardown
}

test_rotate_promote_archives_previous() {
  _setup
  rotate_promote DB_PASS "first-value"
  rotate_promote DB_PASS "second-value"
  assert_file_exists "${ROTATE_SLOT_DIR}/previous"
  _teardown
}

test_rotate_second_value_is_active() {
  _setup
  rotate_promote SECRET_KEY "v1"
  rotate_promote SECRET_KEY "v2"
  local val
  val=$(secret_get SECRET_KEY)
  assert_eq "$val" "v2"
  _teardown
}

test_rotate_rollback_without_previous_fails() {
  _setup
  local result=0
  ( rotate_rollback NO_PREVIOUS_SLOT ) || result=$?
  _teardown
  [[ "$result" -ne 0 ]] || {
    echo "    expected rollback to fail with no previous slot" >&2
    return 1
  }
}

test_rotate_expire_removes_previous_after_grace() {
  _setup
  rotate_promote EXPIRING_KEY "val1"
  rotate_promote EXPIRING_KEY "val2"

  # Backdate the previous slot so grace period has elapsed
  touch -t "$(date -d '1 hour ago' '+%Y%m%d%H%M' 2>/dev/null \
    || date -v-1H '+%Y%m%d%H%M')" \
    "${ROTATE_SLOT_DIR}/previous" 2>/dev/null || true

  ROTATE_GRACE_PERIOD=1
  rotate_expire EXPIRING_KEY

  [[ ! -f "${ROTATE_SLOT_DIR}/previous" ]] || {
    echo "    expected previous slot to be removed after grace period" >&2
    _teardown
    return 1
  }
  _teardown
}

test_rotate_expire_keeps_previous_within_grace() {
  _setup
  rotate_promote KEEP_KEY "val1"
  rotate_promote KEEP_KEY "val2"

  ROTATE_GRACE_PERIOD=9999
  rotate_expire KEEP_KEY

  assert_file_exists "${ROTATE_SLOT_DIR}/previous"
  _teardown
}

test_rotate_validate_name_rejects_invalid() {
  _setup
  local result=0
  ( rotate_promote "bad name" "val" ) || result=$?
  _teardown
  [[ "$result" -ne 0 ]] || {
    echo "    expected invalid name to be rejected" >&2
    return 1
  }
}

test_rotate_audit_entry_written() {
  _setup
  rotate_promote AUDITED_KEY "some-value"
  assert_file_exists "$AUDIT_LOG"
  local entry
  entry=$(< "$AUDIT_LOG")
  assert_contains "$entry" "rotate_promote"
  assert_contains "$entry" "AUDITED_KEY"
  _teardown
}

run_test "rotate_promote stores new secret value"          test_rotate_promote_sets_secret
run_test "rotate_promote creates current slot file"        test_rotate_promote_creates_current_slot
run_test "rotate_promote archives previous slot"           test_rotate_promote_archives_previous
run_test "second rotation makes new value active"          test_rotate_second_value_is_active
run_test "rotate_rollback fails without previous slot"     test_rotate_rollback_without_previous_fails
run_test "rotate_expire removes previous after grace"      test_rotate_expire_removes_previous_after_grace
run_test "rotate_expire keeps previous within grace"       test_rotate_expire_keeps_previous_within_grace
run_test "rotate_promote rejects invalid secret name"      test_rotate_validate_name_rejects_invalid
run_test "rotate_promote writes audit log entry"           test_rotate_audit_entry_written

harness_summary
