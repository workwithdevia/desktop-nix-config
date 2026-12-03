#!/usr/bin/env bash
# Script to format and install NixOS automatically
# Must be run from the NixOS ISO
#
# Interactive usage:
#   ./install.sh
#
# Non-interactive usage (CI/CD):
#   ./install.sh --host pc-wwd
#   HOSTNAME=pc-portatil ./install.sh

set -euo pipefail

# 1. Configure variables
REPO_URL="https://gitlab.com/workwithdevia-group/desktop/nix-config"
REPO_BRANCH="${REPO_BRANCH:-main}"
TARGET_DIR="/mnt/etc/nixos"
AVAILABLE_HOSTS=(pc-wwd pc-portatil)
selected_host="${HOSTNAME:-}"

print_available_hosts() {
  printf '  - %s\n' "${AVAILABLE_HOSTS[@]}"
}

host_is_available() {
  local host

  for host in "${AVAILABLE_HOSTS[@]}"; do
    if [[ "$selected_host" == "$host" ]]; then
      return 0
    fi
  done

  return 1
}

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
    --help | -h)
      echo "Usage: $0 [--host <hostname>]"
      echo ""
      echo "Options:"
      echo "  --host <hostname>  Install the specified host (non-interactive)"
      echo "  --help             Show this help"
      echo ""
      echo "Available hosts:"
      print_available_hosts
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
  echo "  NixOS Installation Assistant — WWD"
  echo "=================================================="
  echo ""
  echo "Available hosts:"
  print_available_hosts
  echo ""
  read -r -p "Enter the host name to install: " selected_host
fi

if [[ -z "$selected_host" ]]; then
  echo "❌ Error: the host name cannot be empty."
  exit 1
fi

if ! host_is_available; then
  echo "❌ Error: host '$selected_host' does not exist in the repository."
  echo "   Available hosts: ${AVAILABLE_HOSTS[*]}"
  exit 1
fi

echo ""
echo "🖥️  Selected host: $selected_host"
echo "📂 Repository:    $REPO_URL ($REPO_BRANCH)"
echo "💿 Destination:   $TARGET_DIR"
echo ""

# 3. Clone repository
echo "--- Cloning configuration repository ---"
rm -rf "$TARGET_DIR"
git clone --branch "$REPO_BRANCH" "$REPO_URL" "$TARGET_DIR"

# 4. Partition with disko
echo "--- Starting disko partitioning for [$selected_host] ---"
nix run github:nix-community/disko -- --mode disko "$TARGET_DIR/hosts/$selected_host/disk.nix"

# 5. Install NixOS
echo "--- Installing NixOS for [$selected_host] ---"
nixos-install --flake "$TARGET_DIR#$selected_host"

echo ""
echo "=================================================="
echo "  ✅ Installation successful!"
echo "  🔄 You can reboot your computer now."
echo "=================================================="
