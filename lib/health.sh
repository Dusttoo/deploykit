#!/usr/bin/env bash
set -euo pipefail

DEPLOYKIT_ROOT="${DEPLOYKIT_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
source "${DEPLOYKIT_ROOT}/lib/core.sh"

HEALTH_TIMEOUT="${HEALTH_TIMEOUT:-5}"
HEALTH_RETRIES="${HEALTH_RETRIES:-3}"
HEALTH_RETRY_DELAY="${HEALTH_RETRY_DELAY:-2}"

health_check_http() {
  local url="$1"
  local expected_status="${2:-200}"

  require_cmd curl

  local actual_status
  actual_status=$(curl -s -o /dev/null -w "%{http_code}" \
    --max-time    "$HEALTH_TIMEOUT" \
    --connect-timeout "$HEALTH_TIMEOUT" \
    --retry 0 \
    "$url") || actual_status="000"

  [[ "$actual_status" == "$expected_status" ]]
}

health_check_tcp() {
  local host="$1"
  local port="$2"

  require_cmd nc
  nc -z -w "$HEALTH_TIMEOUT" "$host" "$port" >/dev/null 2>&1
}

health_wait() {
  local check_type="$1"
  local target="$2"
  local extra="${3:-}"

  is_integer "$HEALTH_RETRIES" || die "HEALTH_RETRIES must be a positive integer"
  is_integer "$HEALTH_RETRY_DELAY" || die "HEALTH_RETRY_DELAY must be a non-negative integer"

  local attempt=0
  while (( attempt < HEALTH_RETRIES )); do
    (( attempt++ )) || true
    log_info "Health check attempt ${attempt}/${HEALTH_RETRIES}: ${check_type}://${target}"

    local ok=false
    case "$check_type" in
      http) health_check_http "$target" "${extra:-200}" && ok=true || true ;;
      tcp)  health_check_tcp  "$target" "$extra"        && ok=true || true ;;
      *)    die "Unknown health check type: $check_type (expected: http, tcp)" ;;
    esac

    if $ok; then
      log_info "Health check passed"
      return 0
    fi

    if (( attempt < HEALTH_RETRIES )); then
      log_warn "Health check failed, retrying in ${HEALTH_RETRY_DELAY}s..."
      sleep "$HEALTH_RETRY_DELAY"
    fi
  done

  log_error "Health check failed after ${HEALTH_RETRIES} attempt(s): $target"
  return 1
}
