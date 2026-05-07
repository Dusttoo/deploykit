#!/usr/bin/env bash
set -euo pipefail

DEPLOYKIT_ROOT="${DEPLOYKIT_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
source "${DEPLOYKIT_ROOT}/lib/core.sh"

AUDIT_LOG="${AUDIT_LOG:-${DEPLOYKIT_ROOT}/.audit.log}"
AUDIT_CHECKSUM="${AUDIT_CHECKSUM:-${DEPLOYKIT_ROOT}/.audit.sha256}"

_audit_init() {
  if [[ ! -f "$AUDIT_LOG" ]]; then
    touch "$AUDIT_LOG"
    chmod 600 "$AUDIT_LOG"
  fi
}

_audit_update_checksum() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$AUDIT_LOG" > "$AUDIT_CHECKSUM"
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$AUDIT_LOG" > "$AUDIT_CHECKSUM"
  else
    log_warn "No sha256sum or shasum found; skipping checksum update"
  fi
}

audit_log() {
  local action="$1"
  local subject="$2"
  local detail="${3:-}"

  _audit_init

  local entry
  entry="$(timestamp) action=${action} subject=${subject} user=${USER:-unknown} pid=$$${detail:+ detail=\"${detail}\"}"
  printf '%s\n' "$entry" >> "$AUDIT_LOG"

  _audit_update_checksum
}

audit_verify() {
  [[ -f "$AUDIT_LOG" ]]      || die "Audit log not found: $AUDIT_LOG"
  [[ -f "$AUDIT_CHECKSUM" ]] || die "Audit checksum file not found: $AUDIT_CHECKSUM"

  local ok=false
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum -c "$AUDIT_CHECKSUM" >/dev/null 2>&1 && ok=true
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 -c "$AUDIT_CHECKSUM" >/dev/null 2>&1 && ok=true
  else
    die "No sha256sum or shasum found; cannot verify audit log"
  fi

  if $ok; then
    log_info "Audit log integrity verified: $AUDIT_LOG"
  else
    die "Audit log integrity check FAILED — log may have been tampered: $AUDIT_LOG"
  fi
}

audit_tail() {
  local lines="${1:-20}"
  if [[ ! -f "$AUDIT_LOG" ]]; then
    echo "(no audit log)"
    return 0
  fi
  tail -n "$lines" "$AUDIT_LOG"
}
