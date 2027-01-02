#!/usr/bin/env bash
# Install NixOS from a trusted LiveUSB. Bootstrap secrets are decrypted on the
# administration PC and transferred over SSH; no SSH agent is forwarded.
set -euo pipefail

if ((EUID != 0)); then
  echo "ERROR: run the installer as root (for example: sudo nix run .#install -- ...)." >&2
  exit 1
fi

REPO_URL="${REPO_URL:-https://github.com/workwithdevia/desktop-nix-config}"
REPO_BRANCH="${REPO_BRANCH:-main}"
DECLARATIONS_URL="${NIX_HOSTS_REPO_URL:-https://github.com/workwithdevia/desktop-nix-host}"
DECLARATIONS_BRANCH="${NIX_HOSTS_REPO_BRANCH:-main}"
TARGET_PARENT="$(mktemp -d)"
TARGET_DIR="$TARGET_PARENT/nix-config"
bootstrap_dir=""
cleanup() {
  if [[ -n "$bootstrap_dir" ]]; then
    rm -rf -- "$bootstrap_dir"
  fi
  rm -rf -- "$TARGET_PARENT"
}
trap cleanup EXIT
NIX_FLAGS=(--extra-experimental-features "nix-command flakes")
host_key=""
bootstrap_plaintext=""
declarations_dir="${NIX_HOSTS_DIR:-}"
selected_host="${HOSTNAME:-}"
environment_args=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --host)
      (($# >= 2)) || {
        echo "ERROR: missing host after --host." >&2
        exit 2
      }
      selected_host="$2"
      shift 2
      ;;
    --environment | --default-environment)
      (($# >= 2)) || {
        echo "ERROR: missing environment after $1." >&2
        exit 2
      }
      environment_args+=("$1" "$2")
      shift 2
      ;;
    --host-key)
      (($# >= 2)) || {
        echo "ERROR: missing path after --host-key." >&2
        exit 2
      }
      host_key="$2"
      shift 2
      ;;
    --bootstrap-plaintext)
      (($# >= 2)) || {
        echo "ERROR: missing path after --bootstrap-plaintext." >&2
        exit 2
      }
      bootstrap_plaintext="$2"
      shift 2
      ;;
    --declarations-dir)
      (($# >= 2)) || {
        echo "ERROR: missing path after --declarations-dir." >&2
        exit 2
      }
      declarations_dir="$2"
      shift 2
      ;;
    --declarations-url)
      (($# >= 2)) || {
        echo "ERROR: missing URL after --declarations-url." >&2
        exit 2
      }
      DECLARATIONS_URL="$2"
      shift 2
      ;;
    --declarations-branch)
      (($# >= 2)) || {
        echo "ERROR: missing branch after --declarations-branch." >&2
        exit 2
      }
      DECLARATIONS_BRANCH="$2"
      shift 2
      ;;
    --help | -h)
      cat <<EOF
Usage: install --host HOST [--declarations-dir DIR | --declarations-url URL] [--declarations-branch BRANCH] [--bootstrap-plaintext /run/user/UID/FILE] [--host-key FILE]

Options:
  --host HOST                  Target host declared in the declarations repository.
  --declarations-dir DIR       Use a local declarations checkout instead of cloning.
  --declarations-url URL       Declarations repository URL (default: ${DECLARATIONS_URL}).
  --declarations-branch NAME   Declarations branch (default: ${DECLARATIONS_BRANCH}).
  --bootstrap-plaintext FILE  Plain bootstrap payload transferred over SSH from
                               the administration PC. Must live under /run or
                               /dev/shm; it is copied to tmpfs and removed.
  --host-key FILE              Legacy/manual host SSH key (no physical user keys).
  --environment NAME           Login environment override (repeatable).
  --default-environment NAME   Default login environment override.
  --help                       Show this help.

The Bitwarden age-plugin is used only on the administration PC. Do not use
SSH agent forwarding to the LiveUSB. Transfer the one-time payload with the
repository's deploy-host-bootstrap helper instead.
EOF
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 2
      ;;
  esac
done

if [[ -z "$selected_host" ]]; then
  echo "=================================================="
  echo "  NixOS Installation Assistant"
  echo "=================================================="
  read -r -p "Enter host name to install: " selected_host
fi
[[ -n "$selected_host" ]] || {
  echo "ERROR: host name cannot be empty." >&2
  exit 1
}
[[ "$selected_host" =~ ^[a-zA-Z][a-zA-Z0-9-]*$ ]] || {
  echo "ERROR: invalid host name." >&2
  exit 1
}
for cmd in git nix sops ssh-keygen ssh-to-age jq mountpoint yq; do
  command -v "$cmd" >/dev/null 2>&1 || {
    echo "ERROR: required command not found: $cmd. Run through nix run .#install." >&2
    exit 1
  }
done

printf '\nHost: %s\nRepository: %s (%s)\n' "$selected_host" "$REPO_URL" "$REPO_BRANCH"
echo '--- Cloning configuration repository ---'
git clone --branch "$REPO_BRANCH" "$REPO_URL" "$TARGET_DIR"

declarations_root="$TARGET_PARENT/desktop-nix-host"
if [[ -n "$declarations_dir" ]]; then
  declarations_dir="$(realpath -e -- "$declarations_dir")"
  [[ -f "$declarations_dir/hosts/$selected_host/host.toml" ]] || {
    echo "ERROR: host '$selected_host' is not declared in $declarations_dir." >&2
    exit 1
  }
  mkdir -p "$declarations_root"
  cp -a -- "$declarations_dir/." "$declarations_root/"
  rm -rf -- "$declarations_root/.git"
else
  echo '--- Cloning host declarations repository ---'
  git clone --branch "$DECLARATIONS_BRANCH" "$DECLARATIONS_URL" "$declarations_root"
fi
export SOPS_CONFIG="$TARGET_DIR/.sops.yaml"
host_toml="$declarations_root/hosts/$selected_host/host.toml"
[[ -f "$host_toml" ]] || {
  echo "ERROR: host '$selected_host' does not exist." >&2
  exit 1
}
disko_disks="$(nix "${NIX_FLAGS[@]}" eval --no-write-lock-file --json \
  --apply 'devices: builtins.attrNames devices.disk' \
  "$declarations_root#nixosConfigurations.$selected_host.config.disko.devices")" || {
  echo "ERROR: host '$selected_host' has no evaluated Disko configuration in its host declarations." >&2
  exit 1
}
[[ "$disko_disks" != '[]' ]] || {
  echo "ERROR: host '$selected_host' has no configured Disko disk devices in its host declarations." >&2
  exit 1
}

if ((${#environment_args[@]} > 0)); then
  set_environments="$TARGET_DIR/scripts/set-environments.sh"
  [[ -f "$set_environments" ]] || set_environments="${SET_ENVIRONMENTS_SCRIPT:?environment selection script not found}"
  [[ -f "$set_environments" ]] || {
    echo "ERROR: environment selection script is unavailable." >&2
    exit 1
  }
  DECLARATION_ROOT="$declarations_root" bash "$set_environments" "$selected_host" "${environment_args[@]}"
  nix "${NIX_FLAGS[@]}" eval --no-write-lock-file \
    "$declarations_root#nixosConfigurations.$selected_host.config.system.build.toplevel.drvPath" >/dev/null
fi

host_users="$(TOML_FILE="$host_toml" nix "${NIX_FLAGS[@]}" eval --no-write-lock-file --impure --raw --expr \
  'builtins.concatStringsSep " " (builtins.fromTOML (builtins.readFile (builtins.getEnv "TOML_FILE"))).users')"

runtime_root=/dev/shm
[[ -d "$runtime_root" && -w "$runtime_root" ]] || {
  echo "ERROR: no writable /dev/shm tmpfs directory." >&2
  exit 1
}
bootstrap_dir="$(mktemp -d "$runtime_root/nixos-bootstrap.XXXXXX")"
chmod 0700 "$bootstrap_dir"

declare -A user_key_files=()
declare -A user_key_paths=()
host_user_count=0
for _ in $host_users; do host_user_count=$((host_user_count + 1)); done

if [[ -n "$bootstrap_plaintext" ]]; then
  [[ -r "$bootstrap_plaintext" ]] || {
    echo "ERROR: cannot read bootstrap payload: $bootstrap_plaintext" >&2
    exit 1
  }
  case "$bootstrap_plaintext" in
    /run/* | /dev/shm/*) ;;
    *)
      echo "ERROR: plaintext bootstrap must be transferred to /run or /dev/shm, not persistent storage." >&2
      exit 1
      ;;
  esac

  bootstrap_file="$bootstrap_dir/bootstrap-secrets.yaml"
  install -m 0600 -- "$bootstrap_plaintext" "$bootstrap_file"
  rm -f -- "$bootstrap_plaintext"

  echo '--- Reading one-time payload received from the administration PC ---'
  host_key="$bootstrap_dir/ssh_host_ed25519_key"
  yq -er '.host.ssh_host_ed25519_key' "$bootstrap_file" >"$host_key"
  chmod 0600 "$host_key"
  ssh-keygen -y -P "" -f "$host_key" >"$host_key.pub" || {
    echo "ERROR: host SSH private key must be an unencrypted Ed25519 key." >&2
    exit 1
  }

  for user in $host_users; do
    flake_ref="$declarations_root#nixosConfigurations.$selected_host.config.home-manager.users.$user.my.sopsIdentity"
    mode="$(nix "${NIX_FLAGS[@]}" eval --raw --no-write-lock-file "$flake_ref.mode")"
    if [[ "$mode" != physical ]]; then
      continue
    fi

    key_path="$(nix "${NIX_FLAGS[@]}" eval --raw --no-write-lock-file "$flake_ref.sshPrivateKey")"
    key_name="${key_path##*/}"
    key_relative="${key_path#/home/"$user"/.ssh/}"
    [[ "$key_path" == "/home/$user/.ssh/"* && -n "$key_relative" && "$key_relative" != */* && "$key_relative" != "." && "$key_relative" != ".." ]] || {
      echo "ERROR: physical SSH key must be a single file directly inside /home/$user/.ssh/." >&2
      exit 1
    }

    user_key="$bootstrap_dir/$user-sops-ssh-key"
    yq -er ".users[\"$user\"].sops_ed25519" "$bootstrap_file" >"$user_key" || {
      echo "ERROR: bootstrap payload has no physical SOPS key for $user." >&2
      exit 1
    }
    chmod 0600 "$user_key"
    ssh-keygen -y -P "" -f "$user_key" >"$user_key.pub" || {
      echo "ERROR: the physical SOPS SSH key for $user must be unencrypted Ed25519." >&2
      exit 1
    }
    [[ "$(awk '{print $1}' "$user_key.pub")" == ssh-ed25519 ]] || {
      echo "ERROR: the physical SOPS key for $user is not Ed25519." >&2
      exit 1
    }

    physical_age_key="$(ssh-to-age -private-key -i "$user_key")"
    user_secrets="$declarations_root/hosts/$selected_host/users/$user.secrets.yaml"
    if [[ ! -f "$user_secrets" ]]; then
      if ((host_user_count > 1)); then
        echo "ERROR: multi-user host requires hosts/$selected_host/users/$user.secrets.yaml; refusing shared secrets." >&2
        exit 1
      fi
      user_secrets="$declarations_root/hosts/$selected_host/secrets.yaml"
    fi
    [[ -f "$user_secrets" ]] || {
      echo "ERROR: SOPS file for $user is missing." >&2
      exit 1
    }
    env -u SOPS_AGE_KEY_FILE -u SOPS_AGE_KEY_CMD \
      -u SOPS_AGE_SSH_PRIVATE_KEY_FILE -u SOPS_AGE_SSH_PRIVATE_KEY_CMD \
      -u SSH_AUTH_SOCK SOPS_AGE_KEY="$physical_age_key" \
      sops --config /dev/null decrypt "$user_secrets" >/dev/null || {
      echo "ERROR: physical SSH key for $user cannot decrypt $user_secrets. Add its ssh-to-age recipient before installation." >&2
      exit 1
    }

    user_key_files["$user"]="$user_key"
    user_key_paths["$user"]="$key_path"
    echo "OK: physical SOPS identity verified for $user."
  done
  ((${#user_key_files[@]} > 0)) || {
    echo "ERROR: bootstrap payload supplied but no user is configured for physical SOPS." >&2
    exit 1
  }
elif [[ -n "$host_key" && -r "$host_key" ]]; then
  for user in $host_users; do
    flake_ref="$declarations_root#nixosConfigurations.$selected_host.config.home-manager.users.$user.my.sopsIdentity"
    mode="$(nix "${NIX_FLAGS[@]}" eval --raw --no-write-lock-file "$flake_ref.mode")"
    if [[ "$mode" == physical ]]; then
      echo "ERROR: $user uses a physical SOPS key; --bootstrap-plaintext is required." >&2
      exit 1
    fi
  done
  [[ -r "$host_key.pub" ]] || ssh-keygen -y -P "" -f "$host_key" >"$host_key.pub"
else
  echo "ERROR: provide --bootstrap-plaintext from the administration PC or a legacy --host-key." >&2
  exit 1
fi

[[ -r "$host_key" && -r "$host_key.pub" ]] || {
  echo "ERROR: host SSH key material is incomplete." >&2
  exit 1
}

# Before partitioning, confirm that the host key decrypts all password hashes.
verify="$TARGET_DIR/scripts/secrets/verify-user-password.sh"
[[ -f "$verify" ]] || verify="${VERIFY_PASSWORD_SCRIPT:?verification script not found}"
IMPLEMENTATION_ROOT="$TARGET_DIR" DECLARATION_ROOT="$declarations_root" \
  bash "$verify" "$selected_host" "$host_key"

echo "--- Starting disko partitioning for [$selected_host] ---"
nix "${NIX_FLAGS[@]}" run --no-write-lock-file github:nix-community/disko -- --mode disko --flake "$declarations_root#$selected_host"

# The system host key must exist before first activation (neededForUsers).
install -d -m 0755 /mnt/etc/ssh
install -m 0600 "$host_key" /mnt/etc/ssh/ssh_host_ed25519_key
install -m 0644 "$host_key.pub" /mnt/etc/ssh/ssh_host_ed25519_key.pub

# /home is tmpfs. Install physical user SOPS keys into impermanence backing storage.
if ((${#user_key_files[@]} > 0)); then
  mountpoint -q /mnt/persist || {
    echo "ERROR: /mnt/persist is not mounted after disko; refusing to put user keys in ephemeral storage." >&2
    exit 1
  }
  for user in "${!user_key_files[@]}"; do
    flake_ref="$declarations_root#nixosConfigurations.$selected_host.config"
    uid_json="$(nix "${NIX_FLAGS[@]}" eval --no-write-lock-file --json "$flake_ref.users.users.$user.uid")"
    uid="$(jq -r . <<<"$uid_json")"
    primary_group="$(nix "${NIX_FLAGS[@]}" eval --no-write-lock-file --raw "$flake_ref.users.users.$user.group")"
    gid_json="$(nix "${NIX_FLAGS[@]}" eval --no-write-lock-file --json "$flake_ref.users.groups.$primary_group.gid")"
    gid="$(jq -r . <<<"$gid_json")"
    persist_ssh_dir="/mnt/persist/home/$user/.ssh"
    install -d -m 0700 -o "$uid" -g "$gid" "$persist_ssh_dir"
    key_name="${user_key_paths[$user]##*/}"
    install -m 0600 -o "$uid" -g "$gid" "${user_key_files[$user]}" "$persist_ssh_dir/$key_name"
    install -m 0644 -o "$uid" -g "$gid" "${user_key_files[$user]}.pub" "$persist_ssh_dir/$key_name.pub"
    echo "OK: installed persistent physical SOPS key for $user at /home/$user/.ssh/$key_name."
  done
fi

echo '--- Installing NixOS ---'
nixos-install --no-root-passwd --flake "$declarations_root#$selected_host"

for user in $host_users; do
  if ! awk -F: -v name="$user" '$1 == name && $2 != "" && $2 !~ /^[!*]/ {found=1} END {exit !found}' /mnt/etc/shadow; then
    echo "ERROR: '$user' has no usable password hash in /mnt/etc/shadow. Do not reboot." >&2
    exit 1
  fi
done

cat <<'EOF'

==================================================
  Installation successful.
  Bitwarden was used on the administration PC only.
  No SSH agent was forwarded to the LiveUSB.
  The installed host uses its physical SSH key for Home Manager SOPS.
  Reboot when ready.
==================================================
EOF
