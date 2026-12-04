#!/usr/bin/env bash
set -euo pipefail

host="${1:-pc-wwd}"
if (($# > 0)); then
  shift
fi

case "$host" in
  pc-wwd | pc-portatil) ;;
  *)
    printf 'Unknown host: %s\n' "$host" >&2
    printf 'Usage: %s [pc-wwd|pc-portatil] [absolute-root-path ...]\n' "$0" >&2
    exit 2
    ;;
esac

home="${HOME:?HOME is not set}"
user="${SUDO_USER:-${USER:-$(basename "$home")}}"
root_paths=("$@")
if ((${#root_paths[@]} == 0)); then
  root_paths=(/etc/ssh /etc/NetworkManager /var/lib/nixos /var/lib/bluetooth /var/log)
fi

for path in "${root_paths[@]}"; do
  if [[ "$path" != /* ]]; then
    printf 'Root paths must be absolute: %s\n' "$path" >&2
    exit 2
  fi
done

flake_attr=".#nixosConfigurations.${host}.config.environment.persistence.\"/persist\""
persistence="$(
  nix --extra-experimental-features "nix-command flakes" eval \
    --json \
    "$flake_attr" \
    --apply '
      persistence: {
        directories = map (entry: entry.directory or entry) persistence.directories;
        files = map (entry: entry.file or entry) persistence.files;
        users = builtins.mapAttrs (_: user: {
          directories = map (entry: entry.directory or entry) user.directories;
          files = map (entry: entry.file or entry) user.files;
        }) persistence.users;
      }
    '
)"

if ! jq -e --arg user "$user" '.users | has($user)' <<<"$persistence" >/dev/null; then
  printf 'No persistence paths are configured for user %s on %s.\n' "$user" "$host" >&2
  exit 1
fi

mapfile -t root_directories < <(jq -r '.directories[]?' <<<"$persistence")
mapfile -t root_files < <(jq -r '.files[]?' <<<"$persistence")
mapfile -t home_directories < <(jq -r --arg user "$user" '.users[$user].directories[]?' <<<"$persistence")
mapfile -t home_files < <(jq -r --arg user "$user" '.users[$user].files[]?' <<<"$persistence")

persisted_directories=("${root_directories[@]}")
persisted_files=("${root_files[@]}")

for path in "${home_directories[@]}"; do
  if [[ "$path" == /* ]]; then
    persisted_directories+=("${path%/}")
  else
    persisted_directories+=("$home/${path%/}")
  fi
done

for path in "${home_files[@]}"; do
  if [[ "$path" == /* ]]; then
    persisted_files+=("$path")
  else
    persisted_files+=("$home/${path#/}")
  fi
done

is_persisted() {
  local candidate="$1"
  local directory
  local file

  for directory in "${persisted_directories[@]}"; do
    directory="${directory%/}"
    if [[ "$candidate" == "$directory" || "$candidate" == "$directory/"* ]]; then
      return 0
    fi
  done

  for file in "${persisted_files[@]}"; do
    if [[ "$candidate" == "$file" ]]; then
      return 0
    fi
  done

  return 1
}

scan_scope() {
  local title="$1"
  local scope="$2"

  printf '\n%s (%s)\n' "$title" "$scope"
  if [[ ! -d "$scope" ]]; then
    printf '  Does not exist; skipping.\n'
    return
  fi

  find "$scope" \( -type f -o -type l \) -print0 | {
    local found=0
    local file

    while IFS= read -r -d '' file; do
      if ! is_persisted "$file"; then
        printf '  %s\n' "$file"
        found=1
      fi
    done

    if ((found == 0)); then
      printf '  No uncovered files found.\n'
    fi
  }
}

printf 'Read-only persistence audit: host=%s user=%s\n' "$host" "$user"
printf 'On these hosts, /home is mounted as tmpfs: uncovered files there may be lost on reboot.\n'
printf 'The root filesystem is ext4 according to disk.nix; results outside /home indicate paths not managed by impermanence, not confirmed data loss.\n'

scan_scope "Home files not covered by environment.persistence" "$home"

for path in "${root_paths[@]}"; do
  scan_scope "Root files not covered by environment.persistence (informational)" "$path"
done
