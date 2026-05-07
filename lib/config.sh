#!/usr/bin/env bash
set -euo pipefail

DEPLOYKIT_ROOT="${DEPLOYKIT_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
source "${DEPLOYKIT_ROOT}/lib/core.sh"

CONFIG_DIR="${CONFIG_DIR:-${DEPLOYKIT_ROOT}/config}"

# Resolve ${SECRET:name} references in a config value using the secrets vault.
# Requires lib/secrets.sh to be sourced and VAULT_PASS to be set.
_config_resolve_secret_refs() {
  local value="$1"
  local resolved="$value"
  local ref name secret_val

  while [[ "$resolved" =~ \$\{SECRET:([a-zA-Z_][a-zA-Z0-9_]*)\} ]]; do
    name="${BASH_REMATCH[1]}"
    if ! secret_val=$(secret_get "$name" 2>/dev/null); then
      die "Config references undefined secret: $name"
    fi
    resolved="${resolved/\$\{SECRET:${name}\}/$secret_val}"
  done

  printf '%s' "$resolved"
}

# Expand any ${SECRET:name} references in currently-exported variables.
config_resolve_secrets() {
  if ! declare -f secret_get >/dev/null 2>&1; then
    die "config_resolve_secrets: lib/secrets.sh must be sourced first"
  fi

  local var val resolved
  while IFS= read -r var; do
    val="${!var:-}"
    if [[ "$val" == *'${SECRET:'* ]]; then
      resolved=$(_config_resolve_secret_refs "$val")
      export "$var"="$resolved"
      log_info "Resolved secret reference in: $var"
    fi
  done < <(compgen -e)
}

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
