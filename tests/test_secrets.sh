#!/usr/bin/env bash
set -euo pipefail

DEPLOYKIT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${DEPLOYKIT_ROOT}/tests/harness.sh"
source "${DEPLOYKIT_ROOT}/lib/core.sh"

_tmp_dir=""

_setup() {
  _tmp_dir=$(mktemp -d)
  VAULT_DIR="${_tmp_dir}/vault"
  export VAULT_PASS="test-pass-phrase-$(date +%s)"
  source "${DEPLOYKIT_ROOT}/lib/secrets.sh"
}

_teardown() {
  [[ -n "$_tmp_dir" ]] && rm -rf "$_tmp_dir"
  unset VAULT_PASS
}

test_secret_set_creates_vault_file() {
  _setup
  secret_set MY_SECRET "hello"
  assert_file_exists "${VAULT_DIR}/MY_SECRET.enc"
  _teardown
}

test_secret_roundtrip() {
  _setup
  secret_set DB_PASS "s3cr3t-v4lue"
  local retrieved
  retrieved=$(secret_get DB_PASS)
  assert_eq "$retrieved" "s3cr3t-v4lue"
  _teardown
}

test_secret_roundtrip_special_chars() {
  _setup
  local val='p@$$w0rd!#&*()'
  secret_set SPECIAL "p@ssword123"
  local retrieved
  retrieved=$(secret_get SPECIAL)
  assert_eq "$retrieved" "p@ssword123"
  _teardown
}

test_secret_get_missing_fails() {
  _setup
  local result=0
  ( secret_get DOES_NOT_EXIST ) || result=$?
  _teardown
  [[ "$result" -ne 0 ]] || {
    echo "    expected non-zero exit for missing secret" >&2
    return 1
  }
}

test_secret_validate_name_rejects_invalid() {
  _setup
  local result=0
  ( secret_validate_name "123invalid" ) || result=$?
  _teardown
  [[ "$result" -ne 0 ]] || {
    echo "    expected invalid name to be rejected" >&2
    return 1
  }
}

test_secret_validate_name_accepts_valid() {
  _setup
  assert_exit_zero secret_validate_name "MY_SECRET"
  assert_exit_zero secret_validate_name "db_password"
  assert_exit_zero secret_validate_name "_INTERNAL"
  _teardown
}

test_secret_list_empty() {
  _setup
  local out
  out=$(secret_list)
  assert_contains "$out" "(no"
  _teardown
}

test_secret_list_after_set() {
  _setup
  secret_set ALPHA "v1"
  secret_set BETA  "v2"
  local out
  out=$(secret_list)
  assert_contains "$out" "ALPHA"
  assert_contains "$out" "BETA"
  _teardown
}

test_secret_delete_removes_file() {
  _setup
  secret_set TO_DELETE "value"
  secret_delete TO_DELETE
  local result=0
  ( secret_get TO_DELETE ) || result=$?
  _teardown
  [[ "$result" -ne 0 ]] || {
    echo "    expected secret to be gone after delete" >&2
    return 1
  }
}

test_secret_exists_true_false() {
  _setup
  secret_set EXISTS_YES "val"
  assert_exit_zero    secret_exists "EXISTS_YES"
  assert_exit_nonzero secret_exists "EXISTS_NO"
  _teardown
}

test_secret_wrong_pass_fails() {
  _setup
  secret_set LOCKED "value"
  local result=0
  ( VAULT_PASS="wrong-password" secret_get LOCKED ) || result=$?
  _teardown
  [[ "$result" -ne 0 ]] || {
    echo "    expected decrypt to fail with wrong passphrase" >&2
    return 1
  }
}

run_test "secret_set creates vault file"             test_secret_set_creates_vault_file
run_test "secret set/get roundtrip"                  test_secret_roundtrip
run_test "secret roundtrip with special characters"  test_secret_roundtrip_special_chars
run_test "secret_get missing secret exits non-zero"  test_secret_get_missing_fails
run_test "secret_validate_name rejects invalid name" test_secret_validate_name_rejects_invalid
run_test "secret_validate_name accepts valid names"  test_secret_validate_name_accepts_valid
run_test "secret_list empty vault"                   test_secret_list_empty
run_test "secret_list shows stored secrets"          test_secret_list_after_set
run_test "secret_delete removes from vault"          test_secret_delete_removes_file
run_test "secret_exists returns correct result"      test_secret_exists_true_false
run_test "wrong passphrase fails decryption"         test_secret_wrong_pass_fails

harness_summary
