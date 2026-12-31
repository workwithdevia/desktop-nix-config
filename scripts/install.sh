#!/usr/bin/env bash
# Script to format and install NixOS automatically
# Must be run from the NixOS ISO
#
# Interactive usage:
#   ./install.sh
#
# Non-interactive usage (CI/CD):
#   ./install.sh --host desktop
#   HOSTNAME=laptop ./install.sh

set -euo pipefail

# 1. Configure variables
REPO_URL="${REPO_URL:-https://github.com/workwithdevia/desktop-nix-config}"
REPO_BRANCH="${REPO_BRANCH:-main}"
# Outside /mnt: disko mounts the new disks on top of /mnt.
TARGET_DIR="$(mktemp -d)/nix-config"
NIX_FLAGS=(--extra-experimental-features "nix-command flakes")
host_key=""
selected_host="${HOSTNAME:-}"
environment_args=()

# Parse arguments
while [[ $# -gt 0 ]]; do
  case "$1" in
    --host)
      if (($# < 2)); then
        echo "❌ Error: missing host name after --host." >&2
        exit 2
      fi

      selected_host="$2"
      shift 2
      ;;
    --environment | --default-environment)
      if (($# < 2)); then
        echo "❌ Error: missing name after $1." >&2
        exit 2
      fi

      environment_args+=("$1" "$2")
      shift 2
      ;;
    --host-key)
      if (($# < 2)); then
        echo "❌ Error: missing path after --host-key." >&2
        exit 2
      fi

      host_key="$2"
      shift 2
      ;;
    --help | -h)
      echo "Usage: $0 --host-key <ssh_host_ed25519_key> [--host <hostname>]"
      echo ""
      echo "Options:"
      echo "  --host <hostname>  Install the specified host (non-interactive)"
      echo "  --host-key <file>  SSH host private key (with its .pub) that decrypts SOPS"
      echo "  --environment <name>          Login environment (repeatable); default: as declared"
      echo "  --default-environment <name>  Default login environment"
      echo "  --help             Show this help"
      exit 0
      ;;
    *)
      echo "Unknown option: $1"
      exit 1
      ;;
  esac
done

# 2. Validate HOSTNAME
if [[ -z "$selected_host" ]]; then
  echo "=================================================="
  echo "  NixOS Installation Assistant — desktop"
  echo "=================================================="
  echo ""
  read -r -p "Enter the host name to install: " selected_host
fi

if [[ -z "$selected_host" ]]; then
  echo "❌ Error: the host name cannot be empty."
  exit 1
fi

echo ""
echo "🖥️  Selected host: $selected_host"
echo "📂 Repository:    $REPO_URL ($REPO_BRANCH)"
echo "💿 Destination:   $TARGET_DIR"
echo ""

if [[ ! -r "$host_key" || ! -r "$host_key.pub" ]]; then
  echo "❌ Error: --host-key <file> is required (private key and .pub)." >&2
  exit 1
fi

# 3. Clone repository
echo "--- Cloning configuration repository ---"
git clone --branch "$REPO_BRANCH" "$REPO_URL" "$TARGET_DIR"

if [[ ! -f "$TARGET_DIR/hosts/$selected_host/host.toml" ]]; then
  echo "❌ Error: host '$selected_host' does not exist in the repository." >&2
  exit 1
fi

if [[ ! -d "$TARGET_DIR/hosts/$selected_host/disko" ]]; then
  echo "❌ Error: '$selected_host' has no disko/ directory; partition it manually." >&2
  exit 1
fi

if ((${#environment_args[@]} > 0)); then
  set_environments="$TARGET_DIR/scripts/set-environments.sh"
  if [[ ! -f "$set_environments" ]]; then
    echo "❌ Error: this repository cannot select environments; edit host.toml." >&2
    exit 1
  fi
  DECLARATION_ROOT="$TARGET_DIR" bash "$set_environments" "$selected_host" "${environment_args[@]}"
  echo "⚠️  Commit the same selection to your repository, or the next rebuild reverts it."
  # Fail on an invalid selection before touching the disks.
  nix "${NIX_FLAGS[@]}" eval --raw --no-write-lock-file \
    "$TARGET_DIR#nixosConfigurations.$selected_host.config.system.build.toplevel.drvPath" >/dev/null
fi

# Before wiping disks: the host must be able to decrypt the passwords.
verify="$TARGET_DIR/scripts/secrets/verify-user-password.sh"
# A declarations-only repository has no scripts: use the packaged copy.
[[ -f "$verify" ]] || verify="${VERIFY_PASSWORD_SCRIPT:?verification script not found}"
DECLARATION_ROOT="$TARGET_DIR" nix "${NIX_FLAGS[@]}" shell nixpkgs#sops nixpkgs#ssh-to-age -c \
  bash "$verify" "$selected_host" "$host_key"

# 4. Partition with disko
echo "--- Starting disko partitioning for [$selected_host] ---"
nix "${NIX_FLAGS[@]}" run github:nix-community/disko -- --mode disko --flake "$TARGET_DIR#$selected_host"

# The key must exist before the first activation (neededForUsers).
install -d -m 0755 /mnt/etc/ssh
install -m 0600 "$host_key" /mnt/etc/ssh/ssh_host_ed25519_key
install -m 0644 "$host_key.pub" /mnt/etc/ssh/ssh_host_ed25519_key.pub

# 5. Install NixOS
echo "--- Installing NixOS for [$selected_host] ---"
nixos-install --no-root-passwd --flake "$TARGET_DIR#$selected_host"

# nixos-install does not fail when activation fails: it is checked here.
users="$(TOML_FILE="$TARGET_DIR/hosts/$selected_host/host.toml" nix "${NIX_FLAGS[@]}" eval --impure --raw --expr 'builtins.concatStringsSep " " (builtins.fromTOML (builtins.readFile (builtins.getEnv "TOML_FILE"))).users')"
for user in $users; do
  if ! grep -qE "^$user:\\\$" /mnt/etc/shadow; then
    echo "❌ Error: '$user' has no password in /mnt/etc/shadow. Do not reboot." >&2
    exit 1
  fi
done

echo ""
echo "=================================================="
echo "  ✅ Installation successful!"
echo "  🔄 You can reboot your computer now."
echo "=================================================="
