# shellcheck shell=bash
# Read-only: lists files that environment.persistence does not cover.
if (($#)); then
  echo "Usage: persist-audit (takes no arguments)" >&2
  exit 2
fi
home="${HOME:?HOME is not set}"

mapfile -t directories < <(jq -r '.[].directories[]' "$PERSISTED_PATHS")
mapfile -t files < <(jq -r '.[].files[]' "$PERSISTED_PATHS")
# shellcheck disable=SC2153 # set by the Nix wrapper.
mapfile -t scan_paths <<<"$SCAN_PATHS"

is_persisted() {
  local candidate="$1" entry
  for entry in "${directories[@]}"; do
    [[ "$candidate" != "$entry" && "$candidate" != "$entry/"* ]] || return 0
  done
  for entry in "${files[@]}"; do
    [[ "$candidate" != "$entry" ]] || return 0
  done
  return 1
}

scan() {
  local scope="$1" path target found=0
  printf '\n%s\n' "$scope"
  if [[ ! -d "$scope" ]]; then
    echo "  Does not exist; skipped."
    return
  fi
  while IFS= read -r -d '' path; do
    if [[ -L "$path" ]]; then
      target="$(readlink -f -- "$path" || true)"
      # Store links are recreated by every activation.
      [[ "$target" != /nix/store/* ]] || continue
    fi
    if ! is_persisted "$path"; then
      printf '  %q\n' "$path"
      found=1
    fi
  done < <(find "$scope" -xdev \( -type f -o -type l \) -print0 2>/dev/null)
  ((found)) || echo "  No uncovered files found."
}

echo "Persistence audit (read-only). Unreadable paths are skipped."
echo "Uncovered files under $home are lost on reboot; elsewhere they are only unmanaged."
scan "$home"
for path in "${scan_paths[@]}"; do
  [[ -z "$path" ]] || scan "$path"
done
