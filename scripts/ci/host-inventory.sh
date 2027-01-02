#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || {
  echo "Run this inside the repository." >&2
  exit 1
}
cd "$ROOT"
for cmd in nix jq; do command -v "$cmd" >/dev/null || {
  echo "Missing $cmd" >&2
  exit 1
}; done
# shellcheck source=scripts/ci/flake-inventory.sh
source "$ROOT/scripts/ci/flake-inventory.sh"
MODE="${1:-render}"
OUTPUT="docs/generated/host-inventory.md"

render() {
  local markdown
  markdown="$(flake_host_metadata_json | jq -r '
    def safe: tostring | gsub("\\|"; "\\\\|") | gsub("[\\r\\n]"; " ");
    "# Host inventory\n\n" +
    "Generated from `../desktop-nix-host/hosts/<host>/host.toml` and checked against `nixosConfigurations`. Do not edit by hand; run `make host-inventory-update`.\n\n" +
    "| Host | Roles | Compositors | Shell | System | Users | Default profile | Features |\n|---|---|---|---|---|---|---|---|\n" +
    ([to_entries[] | "| `\(.key|safe)` | \((.value.roles|join(", "))|safe) | \(((.value.desktop.compositors // [])|join(" + ")|safe)) | \((.value.desktop.shell // "-")|safe) | \((.value.system // "-")|safe) | \(((.value.users // [])|join(", ")|safe)) | \((.value.defaultWorkProfile // "-")|safe) | \((((.value.features // {})|to_entries|map(select(.value==true)|.key))|join(", ")|safe)) |"] | join("\n")) + "\n"
  ')"
  if command -v prettier >/dev/null 2>&1; then
    printf '%s\n' "$markdown" | prettier --parser markdown
  else
    printf '%s\n' "$markdown"
  fi
}

case "$MODE" in
  names) flake_host_names_json | jq -r '.[]' ;;
  render) render ;;
  update)
    mkdir -p "$(dirname "$OUTPUT")"
    tmp="$(mktemp "${OUTPUT}.XXXXXX")"
    trap 'rm -f "$tmp"' EXIT
    render >"$tmp"
    if [[ -f "$OUTPUT" ]] && cmp -s "$tmp" "$OUTPUT"; then
      echo "Inventory unchanged: $OUTPUT"
    else
      mv "$tmp" "$OUTPUT"
      echo "Inventory updated: $OUTPUT"
    fi
    ;;
  check)
    [[ -f "$OUTPUT" ]] || {
      echo "Missing $OUTPUT; run make host-inventory-update." >&2
      exit 1
    }
    tmp="$(mktemp)"
    trap 'rm -f "$tmp"' EXIT
    render >"$tmp"
    diff -u "$OUTPUT" "$tmp" || {
      echo "Inventory out of date; run make host-inventory-update." >&2
      exit 1
    }
    echo "Inventory in sync."
    ;;
  *)
    echo "Usage: $0 {names|render|update|check}" >&2
    exit 2
    ;;
esac
