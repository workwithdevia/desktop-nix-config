#!/usr/bin/env bash
# Regenerates hosts/<host>/persisted-paths.json. Review the diff before committing.
set -Eeuo pipefail

cd "$(git rev-parse --show-toplevel)"
tmp="$(mktemp)"
trap 'rm -f -- "$tmp"' EXIT

for meta in hosts/*/host.toml; do
  host="$(basename "$(dirname "$meta")")"
  # Hosts that were not 'git add'ed do not exist for the flake.
  git ls-files --error-unmatch "$meta" >/dev/null 2>&1 || continue
  nix --extra-experimental-features "nix-command flakes" eval --json \
    --no-write-lock-file ".#lib.persistedPaths.$host" >"$tmp"
  jq -S . "$tmp" >"hosts/$host/persisted-paths.json"
  echo "Updated hosts/$host/persisted-paths.json"
done
