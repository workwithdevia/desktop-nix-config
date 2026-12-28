#!/usr/bin/env bash
# Shared read-only accessors for the Nix flake host inventory.
set -Eeuo pipefail

flake_host_names_json() {
  local result
  result="$(nix eval --json --no-write-lock-file .#nixosConfigurations --apply builtins.attrNames)"
  jq -e 'type == "array" and length > 0 and all(.[]; type == "string")' <<<"$result" >/dev/null || {
    echo "nixosConfigurations did not return a valid host list." >&2
    return 1
  }
  printf '%s\n' "$result"
}

# Validated metadata, including features contributed by roles.
flake_host_metadata_json() {
  nix eval --json --no-write-lock-file .#lib.inventory
}
