#!/usr/bin/env bash
# Regenera hosts/<host>/persisted-paths.json. Revisa el diff antes del commit.
set -Eeuo pipefail

cd "$(git rev-parse --show-toplevel)"
tmp="$(mktemp)"
trap 'rm -f -- "$tmp"' EXIT

for meta in hosts/*/meta.nix; do
  host="$(basename "$(dirname "$meta")")"
  # Los hosts sin 'git add' no existen para el flake.
  git ls-files --error-unmatch "$meta" >/dev/null 2>&1 || continue
  nix --extra-experimental-features "nix-command flakes" eval --json \
    --no-write-lock-file ".#lib.persistedPaths.$host" >"$tmp"
  jq -S . "$tmp" >"hosts/$host/persisted-paths.json"
  echo "Actualizado hosts/$host/persisted-paths.json"
done
