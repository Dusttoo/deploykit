#!/usr/bin/env bash
set -euo pipefail

DEPLOYKIT_ROOT="${DEPLOYKIT_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
source "${DEPLOYKIT_ROOT}/lib/core.sh"

CONFIG_DIR="${CONFIG_DIR:-${DEPLOYKIT_ROOT}/config}"

config_load() {
  local env="${1:-}"
  [[ -n "$env" ]] || die "config_load: environment name required"

  local config_file="${CONFIG_DIR}/${env}.env"
  [[ -f "$config_file" ]] || die "Config file not found: $config_file"

  # Validate syntax in a subshell before sourcing into the current shell
  (
    set -euo pipefail
    set -a
    # shellcheck source=/dev/null
    source "$config_file"
  ) || die "Failed to parse config: $config_file"

  set -a
  # shellcheck source=/dev/null
  source "$config_file"
  set +a

  log_info "Loaded config: ${env}.env"
}

config_validate() {
  local -a required_vars=("$@")
  local missing=0

  for var in "${required_vars[@]}"; do
    if [[ -z "${!var:-}" ]]; then
      log_error "Missing required config var: $var"
      (( missing++ )) || true
    fi
  done

  (( missing == 0 )) || die "Config validation failed: $missing missing variable(s)"
  log_info "Config validated: ${#required_vars[@]} variable(s) OK"
}

config_get() {
  local key="$1"
  local default="${2:-}"
  printf '%s' "${!key:-$default}"
}

config_list() {
  local config_file="${CONFIG_DIR}/${1:-}.env"
  [[ -f "$config_file" ]] || die "Config file not found: $config_file"
  grep -v '^\s*#' "$config_file" | grep -v '^\s*$' | cut -d= -f1
}
