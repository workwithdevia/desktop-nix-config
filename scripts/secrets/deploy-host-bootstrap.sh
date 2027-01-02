#!/usr/bin/env bash
# Provision physical Home Manager SOPS identities to a LiveUSB or existing host.
# Existing hosts use the user's canonical ~/.ssh path, persisted by Impermanence.
# No sudo or SSH agent forwarding is required on an existing host.
# DEPLOY_HOST_BOOTSTRAP_V2
set -Eeuo pipefail
umask 077

usage() {
  cat <<'USAGE'
Usage:
  deploy-host-bootstrap HOST SSH_TARGET
  deploy-host-bootstrap HOST SSH_TARGET --existing

Examples:
  cd ~/desktop-nix-host && nix run .#deploy-host-bootstrap -- laptop nixos@192.168.1.120
  cd ~/desktop-nix-host && nix run .#deploy-host-bootstrap -- laptop operator@192.168.1.50 --existing

For an existing host, the SSH identity is installed in the user's .ssh directory.
The target's .ssh directory must be persisted by Impermanence under /persist.
No sudo password or SSH agent forwarding is required.
USAGE
}

case "$#" in
  2) existing=0 ;;
  3)
    [[ "$3" == '--existing' ]] || {
      usage >&2
      exit 2
    }
    existing=1
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac

((EUID != 0)) || {
  echo 'Run as the administration user, without sudo.' >&2
  exit 1
}
host="$1"
target="$2"
declarations_url="${NIX_HOSTS_REPO_URL:-https://github.com/workwithdevia/desktop-nix-host}"
declarations_branch="${NIX_HOSTS_REPO_BRANCH:-main}"
[[ "$host" =~ ^[a-zA-Z][a-zA-Z0-9-]*$ ]] || {
  echo "Invalid host name: $host" >&2
  exit 2
}

for cmd in age age-plugin-sshagent awk chmod git install mktemp nix realpath rm scp ssh ssh-keygen yq; do
  command -v "$cmd" >/dev/null 2>&1 || {
    echo "Missing dependency: $cmd" >&2
    exit 1
  }
done

if [[ -n "${IMPLEMENTATION_ROOT:-}" ]]; then
  root="$(realpath -e -- "$IMPLEMENTATION_ROOT")" || {
    echo "Invalid implementation root: $IMPLEMENTATION_ROOT" >&2
    exit 1
  }
else
  root="$(git rev-parse --show-toplevel 2>/dev/null)" || {
    echo 'Run from inside desktop-nix-config.' >&2
    exit 1
  }
fi
cd "$root"
declaration_root="${NIX_HOSTS_ROOT:-$(dirname "$root")/desktop-nix-host}"
declaration_root="$(realpath -e -- "$declaration_root")"
flake_ref="${NIX_FLAKE_REF:-$declaration_root}"
[[ -d "$declaration_root/hosts" && -d "$declaration_root/identities" ]] || {
  echo "Declarations repository is missing hosts/ or identities/: $declaration_root" >&2
  exit 1
}
remote_installer="$root/scripts/secrets/install-user-sops-identity.sh"
[[ -r "$remote_installer" ]] || {
  echo "Missing remote installer: $remote_installer" >&2
  exit 1
}

descriptor_root="$(realpath -e -- "$declaration_root/identities")"
descriptor="$(realpath -e -- "$descriptor_root/administration/bitwarden.age-plugin-sshagent.identity")"
[[ "$descriptor" == "$descriptor_root/"* && -r "$descriptor" ]] || {
  echo 'Administration Bitwarden descriptor resolves outside identities/ or is unreadable.' >&2
  exit 1
}
bootstrap_file="/dev/shm/desktop-nix-bootstrap-$host.age"
[[ -r "$bootstrap_file" ]] || {
  echo 'Encrypted bootstrap is missing; run create-host-bootstrap first.' >&2
  exit 1
}

agent="${BOOTSTRAP_SSH_AUTH_SOCK:-}"
if [[ -z "$agent" ]]; then
  runtime_dir="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
  candidate="$runtime_dir/qs-bitwarden-cli/ssh-agent.sock"
  if [[ -S "$candidate" ]]; then
    agent="$candidate"
  else
    agent="${SSH_AUTH_SOCK:-}"
  fi
fi
[[ -n "$agent" && -S "$agent" ]] || {
  echo 'Bitwarden SSH agent socket unavailable. Unlock Bitwarden on the administration PC.' >&2
  exit 1
}

tmp="$(mktemp -d /dev/shm/nixos-bootstrap-deploy.XXXXXX)"
chmod 0700 "$tmp"
remote_script=''
remote_key=''
remote_pub=''
cleanup() {
  if [[ -n "$remote_script" ]]; then
    ssh -T -o ConnectTimeout=4 -o ForwardAgent=no "$target" \
      rm -f -- "$remote_key" "$remote_pub" "$remote_script" >/dev/null 2>&1 || true
  fi
  rm -rf -- "$tmp"
}
trap cleanup EXIT INT TERM

SSH_AUTH_SOCK="$agent" age --decrypt --identity "$descriptor" \
  --output "$tmp/bootstrap-secrets.yaml" "$bootstrap_file"
chmod 0600 "$tmp/bootstrap-secrets.yaml"

if ((existing == 0)); then
  yq -e '(.host.ssh_host_ed25519_key // "") | length > 0' "$tmp/bootstrap-secrets.yaml" >/dev/null || {
    echo 'Bootstrap payload has no original host SSH key. Recreate it with the original host private key for a new installation.' >&2
    exit 1
  }

  token_file="$(mktemp "$tmp/remote-token.XXXXXX")"
  token="${token_file##*/}"
  rm -f -- "$token_file"
  remote_file="/dev/shm/desktop-nix-bootstrap-$token.yaml"
  ssh -T -o ForwardAgent=no "$target" \
    "set -eu; umask 077; file='$remote_file'; test ! -e \"\$file\"; cat > \"\$file\"; chmod 0600 \"\$file\"" \
    <"$tmp/bootstrap-secrets.yaml"
  rm -f -- "$bootstrap_file"
  printf '\nBootstrap payload transferred to the LiveUSB without agent forwarding.\n'
  printf 'Run on the LiveUSB:\n'
  printf '  sudo nix --extra-experimental-features "nix-command flakes" run github:workwithdevia/desktop-nix-config#install -- --host %q --bootstrap-plaintext %q --declarations-url %q --declarations-branch %q\n' \
    "$host" "$remote_file" "$declarations_url" "$declarations_branch"
  printf 'The installer copies user keys into /persist/home/<user>/.ssh and removes the plaintext payload.\n'
  exit 0
fi

host_toml="$declaration_root/hosts/$host/host.toml"
[[ -r "$host_toml" ]] || {
  echo "Missing hosts/$host/host.toml." >&2
  exit 1
}
host_users="$(TOML_FILE="$host_toml" nix --extra-experimental-features 'nix-command flakes' eval --impure --raw --expr 'builtins.concatStringsSep " " (builtins.fromTOML (builtins.readFile (builtins.getEnv "TOML_FILE"))).users')"
read -r -a host_user_array <<<"$host_users"
physical_count=0
provisioned_count=0
skipped_count=0

for user in "${host_user_array[@]}"; do
  [[ "$user" =~ ^[a-zA-Z_][a-zA-Z0-9_-]*$ ]] || {
    echo "Invalid user name in host.toml: $user" >&2
    exit 1
  }
  mode="$(nix --extra-experimental-features 'nix-command flakes' eval --raw --no-write-lock-file "$flake_ref#nixosConfigurations.$host.config.home-manager.users.$user.my.sopsIdentity.mode")"
  [[ "$mode" == physical ]] || continue
  physical_count=$((physical_count + 1))

  key_path="$(nix --extra-experimental-features 'nix-command flakes' eval --raw --no-write-lock-file "$flake_ref#nixosConfigurations.$host.config.home-manager.users.$user.my.sopsIdentity.sshPrivateKey")"
  [[ "$key_path" == "/home/$user/.ssh/sops_ed25519" ]] || {
    echo "Unexpected physical key path for $user: $key_path" >&2
    exit 1
  }

  key_file="$tmp/$user-sops_ed25519"
  pub_file="$key_file.pub"
  yq -er ".users[\"$user\"].sops_ed25519" "$tmp/bootstrap-secrets.yaml" >"$key_file"
  chmod 0600 "$key_file"
  ssh-keygen -y -P '' -f "$key_file" >"$pub_file" || {
    echo "Invalid or encrypted sops_ed25519 for $user." >&2
    exit 1
  }
  [[ "$(awk '{print $1}' "$pub_file")" == ssh-ed25519 ]] || {
    echo "sops_ed25519 for $user is not Ed25519." >&2
    exit 1
  }
  expected_fingerprint="$(ssh-keygen -lf "$pub_file" | awk 'NR == 1 {print $2}')"
  [[ "$expected_fingerprint" == SHA256:* ]] || {
    echo "Could not derive fingerprint for $user." >&2
    exit 1
  }

  token_file="$(mktemp "$tmp/remote-token.XXXXXX")"
  token="${token_file##*/}"
  rm -f -- "$token_file"
  remote_script="/dev/shm/nixos-sops-$token.install.sh"
  remote_key="/dev/shm/nixos-sops-$token"
  remote_pub="$remote_key.pub"

  # Ship only the public installer first. It checks the existing key remotely;
  # the private key is transferred only when the identity is missing.
  scp -q -o ForwardAgent=no "$remote_installer" "$target:$remote_script"
  check_status=0
  set +e
  ssh -T -o ForwardAgent=no "$target" \
    bash --noprofile --norc "$remote_script" check "$user" "$expected_fingerprint"
  check_status=$?
  set -e

  case "$check_status" in
    0)
      printf '[skip] %s already has the matching persistent SSH identity (%s).\n' "$user" "$expected_fingerprint"
      skipped_count=$((skipped_count + 1))
      ssh -T -o ForwardAgent=no "$target" rm -f -- "$remote_script" || true
      remote_script=''
      remote_key=''
      remote_pub=''
      continue
      ;;
    10)
      printf '[info] %s needs the physical SOPS identity or secure SSH-file permissions; provisioning it without sudo.\n' "$user"
      ;;
    21)
      echo "Existing SSH identity for $user has a different fingerprint. Refusing to overwrite it." >&2
      exit 1
      ;;
    22)
      echo "The target SSH directory is not verified as persistent under /persist. No key was transferred." >&2
      exit 1
      ;;
    *)
      echo "Could not inspect the SSH directory on $target (SSH status $check_status). No private key was transferred." >&2
      exit 1
      ;;
  esac

  scp -q -o ForwardAgent=no "$key_file" "$target:$remote_key"
  scp -q -o ForwardAgent=no "$pub_file" "$target:$remote_pub"
  ssh -T -o ForwardAgent=no "$target" \
    bash --noprofile --norc "$remote_script" install "$user" "$expected_fingerprint" "$remote_key" "$remote_pub" "$remote_script"
  provisioned_count=$((provisioned_count + 1))
  remote_script=''
  remote_key=''
  remote_pub=''
done

((physical_count > 0)) || {
  echo "Host $host has no users configured for physical SOPS." >&2
  exit 1
}
rm -f -- "$bootstrap_file"
printf '\nExisting-host provisioning completed. Provisioned: %s; already present: %s.\n' "$provisioned_count" "$skipped_count"
printf "The identity is available in the user home SSH directory; Impermanence persists it under /persist.\n"
printf 'The host SSH key and NixOS configuration were not changed.\n'
printf 'The one-time encrypted bootstrap has been removed from /dev/shm.\n'
