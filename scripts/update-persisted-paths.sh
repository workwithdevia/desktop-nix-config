#!/usr/bin/env bash
# Regenerates declaration-repo hosts/<host>/persisted-paths.json.
set -Eeuo pipefail

implementation_root="$(git rev-parse --show-toplevel)"
cd "$implementation_root"
declaration_root="${DECLARATION_ROOT:-$(dirname "$implementation_root")/desktop-nix-host}"
declaration_root="$(realpath -e -- "$declaration_root")"
flake_ref="${NIX_FLAKE_REF:-$declaration_root}"
[[ -d "$declaration_root/hosts" ]] || {
  echo "Missing hosts directory in declarations repository: $declaration_root" >&2
  exit 1
}
tmp="$(mktemp)"
trap 'rm -f -- "$tmp"' EXIT

for meta in "$declaration_root"/hosts/*/host.toml; do
  [[ -f "$meta" ]] || continue
  host="$(basename "$(dirname "$meta")")"
  nix_args=(--extra-experimental-features "nix-command flakes" eval --json --no-write-lock-file)
  if [[ -n "${IMPLEMENTATION_ROOT:-}" ]]; then
    nix_args+=(--override-input desktop-nix-config "path:$IMPLEMENTATION_ROOT")
  fi
  nix "${nix_args[@]}" "$flake_ref#lib.persistedPaths.$host" >"$tmp"
  jq -S . "$tmp" >"$declaration_root/hosts/$host/persisted-paths.json"
  echo "Updated $declaration_root/hosts/$host/persisted-paths.json"
done
