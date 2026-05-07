#!/usr/bin/env bash
# Minimal pure-bash test harness. Source this file, define test functions,
# call run_test for each, then call harness_summary to print results.

_DK_PASS=0
_DK_FAIL=0

assert_eq() {
  local actual="$1"
  local expected="$2"
  local msg="${3:-}"
  if [[ "$actual" != "$expected" ]]; then
    printf "    assert_eq failed%s\n      expected: '%s'\n      actual:   '%s'\n" \
      "${msg:+  ($msg)}" "$expected" "$actual" >&2
    return 1
  fi
}

assert_contains() {
  local haystack="$1"
  local needle="$2"
  local msg="${3:-}"
  if [[ "$haystack" != *"$needle"* ]]; then
    printf "    assert_contains failed%s\n      needle: '%s'\n      in:     '%s'\n" \
      "${msg:+  ($msg)}" "$needle" "$haystack" >&2
    return 1
  fi
}

assert_not_contains() {
  local haystack="$1"
  local needle="$2"
  local msg="${3:-}"
  if [[ "$haystack" == *"$needle"* ]]; then
    printf "    assert_not_contains failed%s\n      needle: '%s'\n      found in: '%s'\n" \
      "${msg:+  ($msg)}" "$needle" "$haystack" >&2
    return 1
  fi
}

assert_file_exists() {
  local path="$1"
  if [[ ! -f "$path" ]]; then
    printf "    assert_file_exists failed: '%s'\n" "$path" >&2
    return 1
  fi
}

assert_exit_zero() {
  # ( ) creates a sub-subshell so exit/die in the target doesn't kill the test
  if ! ( "$@" ) >/dev/null 2>&1; then
    printf "    assert_exit_zero failed: %s\n" "$*" >&2
    return 1
  fi
}

assert_exit_nonzero() {
  if ( "$@" ) >/dev/null 2>&1; then
    printf "    assert_exit_nonzero failed (expected failure): %s\n" "$*" >&2
    return 1
  fi
}

run_test() {
  local name="$1"
  local fn="$2"

  local output
  local status=0
  output=$(set +e; ( set -e; "$fn" ) 2>&1) || status=$?

  if (( status == 0 )); then
    printf "  \033[0;32m✓\033[0m %s\n" "$name"
    (( _DK_PASS++ )) || true
  else
    printf "  \033[0;31m✗\033[0m %s\n" "$name"
    if [[ -n "$output" ]]; then
      printf '%s\n' "$output" | sed 's/^/    /'
    fi
    (( _DK_FAIL++ )) || true
  fi
}

harness_summary() {
  local total=$(( _DK_PASS + _DK_FAIL ))
  echo ""
  if (( _DK_FAIL == 0 )); then
    printf "\033[0;32m  All %d test(s) passed\033[0m\n" "$total"
    return 0
  else
    printf "\033[0;31m  %d of %d test(s) failed\033[0m\n" "$_DK_FAIL" "$total"
    return 1
  fi
}
