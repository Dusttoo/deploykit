#!/usr/bin/env bash
set -euo pipefail

RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info()  { printf "${GREEN}[INFO]${NC}  %s\n" "$*" >&2; }
log_warn()  { printf "${YELLOW}[WARN]${NC}  %s\n" "$*" >&2; }
log_error() { printf "${RED}[ERROR]${NC} %s\n" "$*" >&2; }

die() {
  log_error "$*"
  exit 1
}

require_cmd() {
  local cmd="$1"
  command -v "$cmd" >/dev/null 2>&1 || die "Required command not found: $cmd"
}

require_var() {
  local var="$1"
  [[ -n "${!var:-}" ]] || die "Required variable not set: $var"
}

timestamp() {
  date -u '+%Y-%m-%dT%H:%M:%SZ'
}

is_integer() {
  local val="$1"
  [[ "$val" =~ ^[0-9]+$ ]]
}
