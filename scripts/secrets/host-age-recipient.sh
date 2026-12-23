#!/usr/bin/env bash
set -Eeuo pipefail
key="${1:-/etc/ssh/ssh_host_ed25519_key.pub}"
command -v ssh-to-age >/dev/null 2>&1 || {
  echo "Falta ssh-to-age." >&2
  exit 1
}
[[ -r "$key" ]] || {
  echo "No se puede leer la clave pública: $key" >&2
  exit 1
}
recipient="$(ssh-to-age -i "$key")"
[[ "$recipient" =~ ^age1[0-9a-z]+$ ]] || {
  echo "Recipient age inválido." >&2
  exit 1
}
printf 'Host: %s\nRecipient age público: %s\n' "$(hostname)" "$recipient"
if command -v wl-copy >/dev/null 2>&1; then
  uid="$(id -u)"
  runtime_dir="${XDG_RUNTIME_DIR:-/run/user/$uid}"
  export XDG_RUNTIME_DIR="$runtime_dir"
  if [[ -z "${WAYLAND_DISPLAY:-}" ]]; then
    session_env="$(systemctl --user show-environment 2>/dev/null || true)"
    wayland_display="$(printf '%s\n' "$session_env" | sed -n 's/^WAYLAND_DISPLAY=//p' | tail -n 1)"
    [[ -z "$wayland_display" ]] || export WAYLAND_DISPLAY="$wayland_display"
  fi
  if [[ -n "${WAYLAND_DISPLAY:-}" ]]; then printf '%s\n' "$recipient" | wl-copy 2>/dev/null || true; fi
fi
