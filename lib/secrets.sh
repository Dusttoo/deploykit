#!/usr/bin/env bash
set -euo pipefail

DEPLOYKIT_ROOT="${DEPLOYKIT_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
source "${DEPLOYKIT_ROOT}/lib/core.sh"

VAULT_DIR="${VAULT_DIR:-${DEPLOYKIT_ROOT}/.vault}"
# VAULT_PASS must be exported in the caller's environment
VAULT_PASS="${VAULT_PASS:-}"

_vault_file() {
  local name="$1"
  printf '%s/%s.enc' "$VAULT_DIR" "$name"
}

_ensure_vault_dir() {
  mkdir -p "$VAULT_DIR"
  chmod 700 "$VAULT_DIR"
}

secret_validate_name() {
  local name="$1"
  [[ "$name" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]] \
    || die "Invalid secret name '${name}': must match ^[a-zA-Z_][a-zA-Z0-9_]*\$"
}

secret_set() {
  local name="$1"
  local value="$2"

  require_cmd openssl
  secret_validate_name "$name"
  [[ -n "$VAULT_PASS" ]] || die "VAULT_PASS must be set in the environment"
  _ensure_vault_dir

  local vault_file
  vault_file=$(_vault_file "$name")

  printf '%s' "$value" \
    | openssl enc -aes-256-cbc -pbkdf2 -pass pass:"$VAULT_PASS" \
        -out "$vault_file"

  log_info "Secret stored: $name"
}

secret_get() {
  local name="$1"

  require_cmd openssl
  secret_validate_name "$name"
  [[ -n "$VAULT_PASS" ]] || die "VAULT_PASS must be set in the environment"

  local vault_file
  vault_file=$(_vault_file "$name")
  [[ -f "$vault_file" ]] || die "Secret not found: $name"

  openssl enc -d -aes-256-cbc -pbkdf2 -pass pass:"$VAULT_PASS" \
    -in "$vault_file"
}

secret_delete() {
  local name="$1"
  secret_validate_name "$name"

  local vault_file
  vault_file=$(_vault_file "$name")
  [[ -f "$vault_file" ]] || die "Secret not found: $name"

  rm -f "$vault_file"
  log_info "Secret deleted: $name"
}

secret_list() {
  if [[ ! -d "$VAULT_DIR" ]]; then
    echo "(no vault)"
    return 0
  fi

  local -a names=()
  local name
  while IFS= read -r name; do
    names+=("$name")
  done < <(find "$VAULT_DIR" -maxdepth 1 -name '*.enc' -type f \
    | sed 's|.*/||; s|\.enc$||' | sort)

  if (( ${#names[@]} == 0 )); then
    echo "(no secrets)"
    return 0
  fi

  printf '%s\n' "${names[@]}"
}

secret_exists() {
  local name="$1"
  secret_validate_name "$name"
  [[ -f "$(_vault_file "$name")" ]]
}
