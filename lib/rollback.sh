#!/usr/bin/env bash
set -euo pipefail

DEPLOYKIT_ROOT="${DEPLOYKIT_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
source "${DEPLOYKIT_ROOT}/lib/core.sh"

RELEASES_DIR="${RELEASES_DIR:-/var/deploykit/releases}"
CURRENT_LINK="${CURRENT_LINK:-/var/deploykit/current}"
PREVIOUS_LINK="${PREVIOUS_LINK:-/var/deploykit/previous}"

rollback_record() {
  local release_path="$1"
  [[ -d "$release_path" ]] || die "Release directory does not exist: $release_path"

  if [[ -L "$CURRENT_LINK" ]]; then
    local current_target
    current_target=$(readlink "$CURRENT_LINK")
    ln -sfn "$current_target" "$PREVIOUS_LINK"
    log_info "Recorded previous release: $current_target"
  fi

  ln -sfn "$release_path" "$CURRENT_LINK"
  log_info "Current release set to: $release_path"
}

rollback_execute() {
  [[ -L "$PREVIOUS_LINK" ]] || die "No previous release recorded; cannot rollback"

  local previous_target
  previous_target=$(readlink "$PREVIOUS_LINK")
  [[ -d "$previous_target" ]] || die "Previous release directory missing: $previous_target"

  log_warn "Rolling back from $(readlink "$CURRENT_LINK") to: $previous_target"
  ln -sfn "$previous_target" "$CURRENT_LINK"
  log_info "Rollback complete"
}

rollback_list() {
  [[ -d "$RELEASES_DIR" ]] || die "Releases directory not found: $RELEASES_DIR"

  local -a releases
  mapfile -t releases < <(ls -1t "$RELEASES_DIR" 2>/dev/null)

  if (( ${#releases[@]} == 0 )); then
    echo "(no releases)"
    return 0
  fi

  printf '%s\n' "${releases[@]}"
}

rollback_current() {
  [[ -L "$CURRENT_LINK" ]] || die "No current release symlink: $CURRENT_LINK"
  readlink "$CURRENT_LINK"
}
