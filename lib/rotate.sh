#!/usr/bin/env bash

DEPLOYKIT_ROOT="${DEPLOYKIT_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
source "${DEPLOYKIT_ROOT}/lib/core.sh"
source "${DEPLOYKIT_ROOT}/lib/secrets.sh"
source "${DEPLOYKIT_ROOT}/lib/audit.sh"

ROTATE_GRACE_PERIOD="${ROTATE_GRACE_PERIOD:-300}"
ROTATE_SLOT_DIR="${ROTATE_SLOT_DIR:-${VAULT_DIR:-${DEPLOYKIT_ROOT}/.vault}/.slots}"

_slot_path() {
  local slot="$1"   # current | previous
  printf '%s/%s' "$ROTATE_SLOT_DIR" "$slot"
}

_rotate_init() {
  mkdir -p "$ROTATE_SLOT_DIR"
  chmod 700 "$ROTATE_SLOT_DIR"
}

rotate_promote() {
  local name="$1"
  local new_value="$2"

  secret_validate_name "$name"
  _rotate_init

  local current_slot previous_slot
  current_slot=$(_slot_path "current")
  previous_slot=$(_slot_path "previous")

  # Archive current → previous before overwriting
  if [[ -f "$current_slot" ]]; then
    cp "$current_slot" "$previous_slot"
    log_info "Archived current slot to previous for: $name"
  fi

  local tmp_slot="/tmp/deploykit-rotate-${name}-$$"
  secret_set "$name" "$new_value"
  printf '%s' "$name" > "$tmp_slot"
  mv "$tmp_slot" "$current_slot"

  audit_log "rotate_promote" "$name" "grace_period=${ROTATE_GRACE_PERIOD}s"
  log_info "Rotated secret: $name (previous version valid for ${ROTATE_GRACE_PERIOD}s)"
}

rotate_rollback() {
  local name="$1"

  secret_validate_name "$name"

  local previous_slot
  previous_slot=$(_slot_path "previous")
  [[ -f "$previous_slot" ]] || die "No previous rotation slot recorded for: $name"

  local previous_name
  previous_name=$(< "$previous_slot")

  log_warn "Rolling back secret rotation: $name"

  cp "$previous_slot" "$(_slot_path "current")"
  audit_log "rotate_rollback" "$name" "restored previous slot"
  log_info "Rollback complete for: $name"
}

rotate_expire() {
  local name="$1"

  secret_validate_name "$name"

  local previous_slot
  previous_slot=$(_slot_path "previous")
  [[ -f "$previous_slot" ]] || return 0

  local mtime now elapsed
  # stat -c on Linux, stat -f on macOS
  mtime=$(stat -c '%Y' "$previous_slot" 2>/dev/null \
    || stat -f '%m' "$previous_slot")
  now=$(date +%s)
  elapsed=$(( now - mtime ))

  if (( elapsed >= ROTATE_GRACE_PERIOD )); then
    rm -f "$previous_slot"
    audit_log "rotate_expire" "$name" "previous version invalidated after ${elapsed}s"
    log_info "Expired previous version of: $name"
  else
    local remaining=$(( ROTATE_GRACE_PERIOD - elapsed ))
    log_info "Previous version of '$name' expires in ${remaining}s"
  fi
}

rotate_status() {
  local name="$1"

  secret_validate_name "$name"

  local current_slot previous_slot
  current_slot=$(_slot_path "current")
  previous_slot=$(_slot_path "previous")

  printf 'name:     %s\n' "$name"
  printf 'current:  %s\n' "$([ -f "$current_slot" ] && echo active || echo none)"
  printf 'previous: %s\n' "$([ -f "$previous_slot" ] && echo active || echo none)"

  if [[ -f "$previous_slot" ]]; then
    local mtime now elapsed remaining
    mtime=$(stat -c '%Y' "$previous_slot" 2>/dev/null \
      || stat -f '%m' "$previous_slot")
    now=$(date +%s)
    elapsed=$(( now - mtime ))
    remaining=$(( ROTATE_GRACE_PERIOD - elapsed ))
    (( remaining > 0 )) \
      && printf 'expires_in: %ds\n' "$remaining" \
      || printf 'expires_in: expired\n'
  fi
}
