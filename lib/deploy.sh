#!/usr/bin/env bash
set -euo pipefail

DEPLOYKIT_ROOT="${DEPLOYKIT_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
source "${DEPLOYKIT_ROOT}/lib/core.sh"
source "${DEPLOYKIT_ROOT}/lib/health.sh"
source "${DEPLOYKIT_ROOT}/lib/rollback.sh"

DEPLOY_LOCK="${DEPLOY_LOCK:-/tmp/deploykit.lock}"
DEPLOY_HOOKS_DIR="${DEPLOY_HOOKS_DIR:-${DEPLOYKIT_ROOT}/hooks}"

_acquire_lock() {
  exec 9>"$DEPLOY_LOCK"
  flock -n 9 || die "Another deployment is in progress (lock: $DEPLOY_LOCK)"
  log_info "Acquired deploy lock"
}

_release_lock() {
  flock -u 9 2>/dev/null || true
  rm -f "$DEPLOY_LOCK"
}

_run_hooks() {
  local phase="$1"
  local hooks_dir="${DEPLOY_HOOKS_DIR}/${phase}"

  [[ -d "$hooks_dir" ]] || return 0

  local hook
  for hook in "${hooks_dir}"/*.sh; do
    [[ -f "$hook" ]] || continue
    log_info "Running ${phase} hook: $(basename "$hook")"
    bash "$hook" || die "${phase} hook failed: $(basename "$hook")"
  done
}

deploy() {
  local release_path="$1"
  [[ -n "$release_path" ]] || die "deploy: release path required"
  [[ -d "$release_path" ]] || die "Release path is not a directory: $release_path"

  _acquire_lock
  trap '_release_lock' EXIT

  log_info "Starting deployment: $release_path"

  _run_hooks "pre"
  rollback_record "$release_path"
  _run_hooks "post"

  log_info "Deployment complete: $release_path"
}

deploy_with_health_check() {
  local release_path="$1"
  local check_type="$2"
  local target="$3"
  local extra="${4:-}"

  deploy "$release_path"

  log_info "Running post-deploy health check..."
  if ! health_wait "$check_type" "$target" "$extra"; then
    log_error "Post-deploy health check failed — initiating rollback"
    rollback_execute
    die "Deployment failed: health check did not pass"
  fi
}
