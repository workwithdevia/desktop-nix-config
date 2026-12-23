#!/usr/bin/env bash
# Shared read-only accessors for the Nix flake host inventory.
set -Eeuo pipefail

flake_host_names_json() {
  local result
  result="$(nix eval --json --no-write-lock-file .#nixosConfigurations --apply builtins.attrNames)"
  jq -e 'type == "array" and length > 0 and all(.[]; type == "string")' <<<"$result" >/dev/null || {
    echo "nixosConfigurations no devolvió una lista de hosts válida." >&2
    return 1
  }
  printf '%s\n' "$result"
}

flake_host_metadata_json() {
  local names="${1:-$(flake_host_names_json)}" host metadata
  local -a entries=()
  while IFS= read -r host; do
    [[ -f "hosts/$host/meta.nix" ]] || {
      echo "Falta hosts/$host/meta.nix para el host $host." >&2
      return 1
    }
    metadata="$(nix eval --json --file "hosts/$host/meta.nix")"
    jq -e 'type == "object" and has("role") and has("system") and has("users") and (.users|type=="array")' <<<"$metadata" >/dev/null || {
      echo "Metadatos inválidos en hosts/$host/meta.nix." >&2
      return 1
    }
    entries+=("$(jq -cn --arg h "$host" --argjson m "$metadata" '{($h):$m}')")
  done < <(jq -r '.[]' <<<"$names")
  ((${#entries[@]} > 0)) || {
    echo "Inventario vacío." >&2
    return 1
  }
  printf '%s\n' "${entries[@]}" | jq -s 'add'
}
