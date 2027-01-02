#!/usr/bin/env bash
# Shared read-only accessors for the Nix flake host inventory.
set -Eeuo pipefail

flake_inventory_root() {
  if [[ -n "${NIX_FLAKE_REF:-${DECLARATION_ROOT:-}}" ]]; then
    printf '%s\n' "${NIX_FLAKE_REF:-$DECLARATION_ROOT}"
    return
  fi

  local root
  root="$(git rev-parse --show-toplevel)"
  if [[ -d "$root/hosts" && ! -e "$root/.sops.yaml" ]]; then
    printf '%s\n' "$root"
  else
    printf '%s\n' "$(dirname "$root")/desktop-nix-host"
  fi
}

flake_host_names_json() {
  local result flake
  local -a overrides=()
  flake="$(flake_inventory_root)"
  if [[ -n "${IMPLEMENTATION_ROOT:-}" ]]; then
    overrides+=(--override-input desktop-nix-config "path:$IMPLEMENTATION_ROOT")
  fi
  result="$(nix eval "${overrides[@]}" --json --no-write-lock-file "$flake#nixosConfigurations" --apply builtins.attrNames)"
  jq -e 'type == "array" and length > 0 and all(.[]; type == "string")' <<<"$result" >/dev/null || {
    echo "nixosConfigurations did not return a valid host list." >&2
    return 1
  }
  printf '%s\n' "$result"
}

# Validated metadata, including features contributed by roles.
flake_host_metadata_json() {
  local -a overrides=()
  if [[ -n "${IMPLEMENTATION_ROOT:-}" ]]; then
    overrides+=(--override-input desktop-nix-config "path:$IMPLEMENTATION_ROOT")
  fi
  nix eval "${overrides[@]}" --json --no-write-lock-file "$(flake_inventory_root)#lib.inventory"
}
