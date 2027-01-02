#!/usr/bin/env bash
set -Eeuo pipefail

usage() {
  cat <<'EOF'
Usage: scripts/validate-local-hosts.sh [--build]

Always runs the repository formatter, Nix linters, Gitleaks and an evaluation-only
flake check. With --build, runs the complete flake check, including each host's
declared system.build.toplevel derivation.

This script never runs sudo, nixos-rebuild switch or home-manager switch.
The complete report is copied to the Wayland clipboard when wl-copy is available.
EOF
}

main() {
  local build=0
  local implementation_root declaration_root
  local -a flake_args
  implementation_root="$(git rev-parse --show-toplevel)"
  declaration_root="${NIX_HOSTS_ROOT:-$(dirname "$implementation_root")/desktop-nix-host}"
  declaration_root="$(realpath -e -- "$declaration_root")"
  flake_args=(--override-input desktop-nix-config "path:$implementation_root")
  case "${1:-}" in
    "") ;;
    --build) build=1 ;;
    -h | --help)
      usage
      return 0
      ;;
    *)
      usage >&2
      return 2
      ;;
  esac

  run() {
    printf '\n>>> %q' "$1"
    shift
    printf ' %q' "$@"
    printf '\n'
    "$@"
  }

  run "nix fmt" nix fmt -- --check
  run "host repository nix fmt" nix fmt "$declaration_root" -- --check
  run "statix" statix check
  run "host repository statix" statix check "$declaration_root"
  run "deadnix" deadnix --fail .
  run "host repository deadnix" deadnix --fail "$declaration_root"
  run "gitleaks" gitleaks dir --redact --no-banner .
  run "host repository gitleaks" gitleaks dir --redact --no-banner "$declaration_root"
  run "nix flake check (evaluation only)" nix flake check "$declaration_root" "${flake_args[@]}" --no-build --no-write-lock-file

  if ((build)); then
    run "nix flake check (build all host toplevels, one job)" nix flake check "$declaration_root" "${flake_args[@]}" --max-jobs 1 --cores 2 --no-write-lock-file
  fi
}

report="$(mktemp "${TMPDIR:-/tmp}/validate-local-hosts.XXXXXX")"
trap 'rm -f -- "$report"' EXIT
set +e
main "$@" 2>&1 | tee "$report"
status=${PIPESTATUS[0]}
set -e

if command -v wl-copy >/dev/null 2>&1; then
  if [[ -z "${WAYLAND_DISPLAY:-}" ]] && command -v systemctl >/dev/null 2>&1; then
    session_env="$(systemctl --user show-environment 2>/dev/null || true)"
    WAYLAND_DISPLAY="$(printf '%s\n' "$session_env" | sed -n 's/^WAYLAND_DISPLAY=//p' | tail -n1)"
    export WAYLAND_DISPLAY
  fi
  if [[ -z "${XDG_RUNTIME_DIR:-}" ]]; then
    runtime_dir="/run/user/$(id -u)"
    [[ -d "$runtime_dir" ]] && export XDG_RUNTIME_DIR="$runtime_dir"
  fi
  if [[ -n "${WAYLAND_DISPLAY:-}" && -n "${XDG_RUNTIME_DIR:-}" ]]; then
    wl-copy <"$report" 2>/dev/null && echo "\nReport copied to the clipboard." || true
  fi
fi

exit "$status"
