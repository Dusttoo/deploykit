#!/usr/bin/env bash
set -euo pipefail

DEPLOYKIT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${DEPLOYKIT_ROOT}/tests/harness.sh"
source "${DEPLOYKIT_ROOT}/lib/core.sh"

_tmp_dir=""

_setup() {
  _tmp_dir=$(mktemp -d)
  AUDIT_LOG="${_tmp_dir}/audit.log"
  AUDIT_CHECKSUM="${_tmp_dir}/audit.sha256"
  source "${DEPLOYKIT_ROOT}/lib/audit.sh"
}

_teardown() {
  [[ -n "$_tmp_dir" ]] && rm -rf "$_tmp_dir"
}

test_audit_log_creates_file() {
  _setup
  audit_log "test_action" "test_subject"
  assert_file_exists "$AUDIT_LOG"
  _teardown
}

test_audit_log_entry_format() {
  _setup
  audit_log "deploy" "myapp" "env=staging"
  local entry
  entry=$(< "$AUDIT_LOG")
  assert_contains "$entry" "action=deploy"
  assert_contains "$entry" "subject=myapp"
  assert_contains "$entry" "detail="
  _teardown
}

test_audit_log_appends() {
  _setup
  audit_log "first"  "subj1"
  audit_log "second" "subj2"
  local count
  count=$(wc -l < "$AUDIT_LOG")
  [[ "$count" -eq 2 ]] || {
    printf "    expected 2 log lines, got %s\n" "$count" >&2
    _teardown
    return 1
  }
  _teardown
}

test_audit_log_sets_permissions() {
  _setup
  audit_log "perm_test" "subj"
  local perms
  perms=$(stat -c '%a' "$AUDIT_LOG" 2>/dev/null || stat -f '%OLp' "$AUDIT_LOG")
  assert_eq "$perms" "600" "audit log should be mode 600"
  _teardown
}

test_audit_verify_passes_after_log() {
  _setup
  audit_log "verify_test" "subj"
  assert_exit_zero audit_verify
  _teardown
}

test_audit_verify_fails_after_tampering() {
  _setup
  audit_log "tamper_test" "subj"
  # Tamper with the log directly
  echo "injected entry" >> "$AUDIT_LOG"
  local result=0
  ( audit_verify ) || result=$?
  _teardown
  [[ "$result" -ne 0 ]] || {
    echo "    expected audit_verify to fail after tampering" >&2
    return 1
  }
}

test_audit_tail_empty_vault() {
  _setup
  local out
  out=$(audit_tail)
  assert_contains "$out" "(no audit log)"
  _teardown
}

test_audit_tail_returns_lines() {
  _setup
  audit_log "a" "s1"
  audit_log "b" "s2"
  audit_log "c" "s3"
  local out
  out=$(audit_tail 2)
  assert_contains "$out" "action=b"
  assert_contains "$out" "action=c"
  _teardown
}

run_test "audit_log creates log file"           test_audit_log_creates_file
run_test "audit_log entry has correct format"   test_audit_log_entry_format
run_test "audit_log appends multiple entries"   test_audit_log_appends
run_test "audit log file has mode 600"          test_audit_log_sets_permissions
run_test "audit_verify passes on intact log"    test_audit_verify_passes_after_log
run_test "audit_verify fails after tampering"   test_audit_verify_fails_after_tampering
run_test "audit_tail with no log"               test_audit_tail_empty_vault
run_test "audit_tail returns last N lines"      test_audit_tail_returns_lines

harness_summary
