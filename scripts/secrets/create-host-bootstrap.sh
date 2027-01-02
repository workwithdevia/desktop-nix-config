#!/usr/bin/env bash
set -Eeuo pipefail
umask 077

usage() {
  cat <<'USAGE'
Usage:
  create-host-bootstrap HOST [HOST_SSH_PRIVATE_KEY]

Existing host example (no host private key required on the administration PC):
  cd ~/desktop-nix-host && nix run .#create-host-bootstrap -- laptop

New installation example (provide the host's original private key):
  cd ~/desktop-nix-host && nix run .#create-host-bootstrap -- laptop /secure/path/ssh_host_ed25519_key

Run on the administration PC with the Bitwarden SSH agent unlocked.
The helper decrypts system-secrets.yaml through the committed age-plugin-sshagent
identity. It never requires the host private key for an already-installed host.

For users configured with my.sopsIdentity.mode = "physical":
  - require the existing users.<user>.sops_ed25519 AGE envelope in the
    Bitwarden-decryptable host secrets; a missing key is an error;
  - recover it locally through Bitwarden;
  - migrate Home Manager secrets to the physical SSH recipient only.

The encrypted one-time payload is stored only in /dev/shm. It includes the host
private key only when the optional HOST_SSH_PRIVATE_KEY argument is supplied.
No SSH agent is forwarded to the target.
USAGE
}

(($# == 1 || $# == 2)) || {
  usage >&2
  exit 2
}
((EUID != 0)) || {
  echo "Run as the administration user, without sudo." >&2
  exit 1
}

host="$1"
host_key_input="${2:-}"
[[ "$host" =~ ^[a-zA-Z][a-zA-Z0-9-]*$ ]] || {
  echo "Invalid host name: $host" >&2
  exit 2
}

for cmd in age age-plugin-sshagent awk cmp git grep install jq mktemp mv nix realpath sops ssh-add ssh-keygen ssh-to-age yq; do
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
    echo "Run from inside desktop-nix-config." >&2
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
host_dir="$declaration_root/hosts/$host"
system_secrets="$host_dir/system-secrets.yaml"
[[ -f "$host_dir/host.toml" && -f "$system_secrets" ]] || {
  echo "Host declaration or system-secrets.yaml missing for $host." >&2
  exit 1
}

host_key=""
host_age_identity=""
expected_host_recipient="$(TOML_FILE="$host_dir/host.toml" nix --extra-experimental-features 'nix-command flakes' eval --impure --raw --expr '(builtins.fromTOML (builtins.readFile (builtins.getEnv "TOML_FILE"))).hostAgeRecipient')"
[[ "$expected_host_recipient" == age1* ]] || {
  echo "hosts/$host/host.toml has no valid hostAgeRecipient." >&2
  exit 1
}

if [[ -n "$host_key_input" ]]; then
  host_key="$(realpath -- "$host_key_input")"
  [[ -r "$host_key" && "$host_key" != "$root"/* ]] || {
    echo "Host private key must be readable and outside the repository." >&2
    exit 1
  }
fi

admin_agent="${BOOTSTRAP_SSH_AUTH_SOCK:-}"
if [[ -z "$admin_agent" ]]; then
  runtime_dir="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
  candidate="$runtime_dir/qs-bitwarden-cli/ssh-agent.sock"
  if [[ -S "$candidate" ]]; then
    admin_agent="$candidate"
  else
    admin_agent="${SSH_AUTH_SOCK:-}"
  fi
fi
[[ -n "$admin_agent" && -S "$admin_agent" ]] || {
  echo "Bitwarden SSH-agent socket unavailable. Unlock Bitwarden first." >&2
  exit 1
}

runtime_root=/dev/shm
[[ -d "$runtime_root" && -w "$runtime_root" ]] || {
  echo "No writable /dev/shm tmpfs." >&2
  exit 1
}
bootstrap_out="$runtime_root/desktop-nix-bootstrap-$host.age"
[[ ! -e "$bootstrap_out" && ! -L "$bootstrap_out" ]] || {
  echo "Encrypted bootstrap already exists; refusing to overwrite it: $bootstrap_out" >&2
  exit 1
}
tmp="$(mktemp -d "$runtime_root/host-bootstrap.XXXXXX")"
chmod 0700 "$tmp"
cleanup() { rm -rf -- "$tmp"; }
trap cleanup EXIT INT TERM
empty_sops_config="$tmp/empty.sops.yaml"
: >"$empty_sops_config"

# Resolve the administration identity independently from any host user's physical SSH key.
descriptor_root="$(realpath -- "$declaration_root/identities")"
descriptor="$(realpath -- "$descriptor_root/administration/bitwarden.age-plugin-sshagent.identity")" || {
  echo "Administration Bitwarden age-plugin descriptor not found under identities/." >&2
  exit 1
}
case "$descriptor" in
  "$descriptor_root"/*) ;;
  *)
    echo "Invalid administration descriptor path: resolved path escapes identities/: $descriptor" >&2
    exit 1
    ;;
esac
[[ -f "$descriptor" && -r "$descriptor" ]] || {
  echo "Administration Bitwarden age-plugin descriptor is not a readable regular file: $descriptor" >&2
  exit 1
}
comment_recipient="$(awk '/^# public key: / {print $4; exit}' "$descriptor")"
[[ "$comment_recipient" == age1* ]] || {
  echo "Descriptor has no public AGE recipient." >&2
  exit 1
}
bw_recipient="$(SSH_AUTH_SOCK="$admin_agent" age-plugin-sshagent recipient -i "$descriptor" | awk '{for (i=1; i<=NF; i++) if ($i ~ /^age1/) {print $i; exit}}')"
[[ "$bw_recipient" == "$comment_recipient" ]] || {
  echo "The unlocked Bitwarden agent does not match the committed age-plugin descriptor." >&2
  exit 1
}

bitwarden_sops() {
  env -u SOPS_AGE_KEY -u SOPS_AGE_KEY_CMD \
    -u SOPS_AGE_SSH_PRIVATE_KEY_FILE -u SOPS_AGE_SSH_PRIVATE_KEY_CMD \
    -u SOPS_AGE_RECIPIENTS \
    SOPS_AGE_KEY_FILE="$descriptor" SSH_AUTH_SOCK="$admin_agent" \
    sops --config "$empty_sops_config" "$@"
}

# Verify that both the physical host recipient and Bitwarden recovery recipient
# remain attached to the encrypted system document. No host private key is needed.
mapfile -t system_recipients < <(yq -r '.sops.age[].recipient' "$system_secrets" | sort -u)
recipient_present() {
  local expected="$1"
  local candidate
  for candidate in "${system_recipients[@]}"; do
    if [[ "$candidate" == "$expected" ]]; then
      return 0
    fi
  done
  return 1
}
recipient_present "$expected_host_recipient" || {
  echo "system-secrets.yaml does not contain hostAgeRecipient; refusing migration." >&2
  exit 1
}
recipient_present "$bw_recipient" || {
  echo "system-secrets.yaml does not contain the Bitwarden recovery recipient; refusing migration." >&2
  exit 1
}

if [[ -n "$host_key" ]]; then
  ssh-keygen -y -P "" -f "$host_key" >"$tmp/host.pub" || {
    echo "Host key must be an unencrypted Ed25519 key." >&2
    exit 1
  }
  [[ "$(awk '{print $1}' "$tmp/host.pub")" == ssh-ed25519 ]] || {
    echo "Host key must be Ed25519." >&2
    exit 1
  }
  host_age_recipient="$(ssh-to-age -i "$tmp/host.pub")"
  [[ "$host_age_recipient" == "$expected_host_recipient" ]] || {
    echo "Provided host key does not match hostAgeRecipient. For an existing host, omit the optional host-key argument." >&2
    exit 1
  }
  host_age_identity="$(ssh-to-age -private-key -i "$host_key")"
  [[ "$host_age_identity" == AGE-SECRET-KEY-* ]] || {
    echo "Could not derive the host AGE identity." >&2
    exit 1
  }
  env -u SOPS_AGE_KEY_FILE -u SOPS_AGE_KEY_CMD \
    -u SOPS_AGE_SSH_PRIVATE_KEY_FILE -u SOPS_AGE_SSH_PRIVATE_KEY_CMD \
    -u SSH_AUTH_SOCK SOPS_AGE_KEY="$host_age_identity" \
    sops --config "$empty_sops_config" decrypt "$system_secrets" >/dev/null || {
    echo "Provided host key matches the declared recipient but cannot decrypt system-secrets.yaml." >&2
    exit 1
  }
  echo "[ok] Optional host key matches hostAgeRecipient; payload can support a new installation."
else
  echo "[ok] Existing-host mode: no host private key is required on the administration PC."
fi

system_plain="$tmp/system-secrets.plain.yaml"
bitwarden_sops decrypt "$system_secrets" >"$system_plain"
chmod 0600 "$system_plain"

# Validate user password hashes using the Bitwarden-decrypted document. The
# administrator can do this without possessing the laptop's host private key.
host_users="$(TOML_FILE="$host_dir/host.toml" nix --extra-experimental-features 'nix-command flakes' eval --impure --raw --expr 'builtins.concatStringsSep " " (builtins.fromTOML (builtins.readFile (builtins.getEnv "TOML_FILE"))).users')"
read -r -a host_user_array <<<"$host_users"
((${#host_user_array[@]} > 0)) || {
  echo "No users declared for $host." >&2
  exit 1
}
primary_user="$(TOML_FILE="$host_dir/host.toml" nix --extra-experimental-features 'nix-command flakes' eval --impure --raw --expr '(builtins.fromTOML (builtins.readFile (builtins.getEnv "TOML_FILE"))).primaryUser')"
[[ "$primary_user" =~ ^[a-zA-Z_][a-zA-Z0-9_-]*$ ]] || {
  echo "The declared primaryUser is invalid." >&2
  exit 1
}
primary_user_declared=0
for user in "${host_user_array[@]}"; do
  if [[ "$user" == "$primary_user" ]]; then
    primary_user_declared=1
    break
  fi
done
((primary_user_declared == 1)) || {
  echo "The declared primaryUser must be one of the host's declared users." >&2
  exit 1
}
for user in "${host_user_array[@]}"; do
  [[ "$user" =~ ^[a-zA-Z_][a-zA-Z0-9_-]*$ ]] || {
    echo "Invalid user name in host.toml: $user" >&2
    exit 1
  }
  password_hash="$(yq -r ".users[\"$user\"][\"password-hash\"] // \"\"" "$system_plain")"
  [[ "$password_hash" =~ ^\$(y|6|2b)\$ ]] || {
    echo "No valid password hash for $user in system-secrets.yaml." >&2
    exit 1
  }
  echo "[ok] Bitwarden can recover and verify the password hash for $user."
done

# Stage all modifications in tmpfs until every user key and SOPS migration passes.
declare -a physical_users=()
declare -a physical_keys=()
declare -a user_secret_sources=()
declare -a user_secret_staged=()
declare -A seen_users=()
user_count="${#host_user_array[@]}"

for user in "${host_user_array[@]}"; do
  mode="$(nix --extra-experimental-features 'nix-command flakes' eval --raw --no-write-lock-file "$flake_ref#nixosConfigurations.$host.config.home-manager.users.$user.my.sopsIdentity.mode")"
  [[ "$mode" == physical ]] || continue
  [[ -z "${seen_users[$user]:-}" ]] || {
    echo "Duplicate host user: $user" >&2
    exit 1
  }
  seen_users[$user]=1

  key_path="$(nix --extra-experimental-features 'nix-command flakes' eval --raw --no-write-lock-file "$flake_ref#nixosConfigurations.$host.config.home-manager.users.$user.my.sopsIdentity.sshPrivateKey")"
  expected_fingerprint="$(nix --extra-experimental-features 'nix-command flakes' eval --raw --no-write-lock-file "$flake_ref#nixosConfigurations.$host.config.home-manager.users.$user.my.sopsIdentity.fingerprint")"
  key_relative="${key_path#/home/"$user"/.ssh/}"
  [[ "$key_path" == "/home/$user/.ssh/"* && -n "$key_relative" && "$key_relative" != */* && "$key_relative" != . && "$key_relative" != .. ]] || {
    echo "Configured physical key for $user must be one file directly under /home/$user/.ssh/." >&2
    exit 1
  }
  [[ "${key_path##*/}" == sops_ed25519 ]] || {
    echo "Expected the physical SOPS key path to end in sops_ed25519; got $key_path." >&2
    exit 1
  }

  key_file="$tmp/$user-sops_ed25519"
  if ! yq -e ".users[\"$user\"].sops_ed25519 != null and .users[\"$user\"].sops_ed25519 != \"\"" "$system_plain" >/dev/null; then
    echo "Missing existing users.$user.sops_ed25519 in system-secrets.yaml; refusing to generate or replace a physical identity." >&2
    exit 1
  fi
  yq -r ".users[\"$user\"].sops_ed25519" "$system_plain" >"$tmp/$user-sops_ed25519.age"
  grep -q '^-----BEGIN AGE ENCRYPTED FILE-----$' "$tmp/$user-sops_ed25519.age" || {
    echo "users.$user.sops_ed25519 exists but is not an AGE envelope. Refusing to treat plaintext as a Bitwarden-protected key." >&2
    exit 1
  }
  SSH_AUTH_SOCK="$admin_agent" age --decrypt --identity "$descriptor" --output "$key_file" "$tmp/$user-sops_ed25519.age" || {
    echo "Bitwarden could not decrypt users.$user.sops_ed25519." >&2
    exit 1
  }
  echo "[ok] Recovered existing nested sops_ed25519 for $user from system-secrets.yaml."

  chmod 0600 "$key_file"
  ssh-keygen -y -P "" -f "$key_file" >"$tmp/$user-sops_ed25519.pub" || {
    echo "users.$user.sops_ed25519 must be an unencrypted Ed25519 OpenSSH private key." >&2
    exit 1
  }
  [[ "$(awk '{print $1}' "$tmp/$user-sops_ed25519.pub")" == ssh-ed25519 ]] || {
    echo "sops_ed25519 for $user is not Ed25519." >&2
    exit 1
  }
  actual_fingerprint="$(ssh-keygen -lf "$tmp/$user-sops_ed25519.pub" | awk 'NR == 1 {print $2}')"
  [[ "$actual_fingerprint" == "$expected_fingerprint" ]] || {
    echo "Existing sops_ed25519 fingerprint for $user does not match the host-user declaration." >&2
    exit 1
  }
  physical_recipient="$(ssh-to-age -i "$tmp/$user-sops_ed25519.pub")"
  physical_identity="$(ssh-to-age -private-key -i "$key_file")"
  [[ "$physical_recipient" == age1* && "$physical_identity" == AGE-SECRET-KEY-* ]] || {
    echo "Could not derive the physical AGE identity for $user." >&2
    exit 1
  }

  secrets_file="$host_dir/users/$user.secrets.yaml"
  if [[ ! -f "$secrets_file" ]]; then
    if ((user_count > 1)); then
      echo "Host has multiple users; expected hosts/$host/users/$user.secrets.yaml." >&2
      exit 1
    fi
    secrets_file="$host_dir/secrets.yaml"
  fi
  [[ -f "$secrets_file" ]] || {
    echo "No Home Manager SOPS file found for $user." >&2
    exit 1
  }

  for provider in pgp kms gcp_kms azure_kv hc_vault_transit keyservice key_groups shamir_threshold; do
    if yq -e ".sops.$provider != null" "$secrets_file" >/dev/null 2>&1; then
      echo "Unsupported SOPS metadata '$provider' in $secrets_file; refusing a lossy migration." >&2
      exit 1
    fi
  done
  mapfile -t old_recipients < <(yq -r '.sops.age[].recipient' "$secrets_file" | sort -u)
  ((${#old_recipients[@]} > 0)) || {
    echo "No AGE recipients found in $secrets_file." >&2
    exit 1
  }
  for old_recipient in "${old_recipients[@]}"; do
    [[ "$old_recipient" == "$bw_recipient" || "$old_recipient" == "$physical_recipient" ]] || {
      echo "Unexpected AGE recipient $old_recipient in $secrets_file; refusing to remove an unreviewed identity." >&2
      exit 1
    }
  done

  declare -a filter_args=()
  filter_count=0
  for rule in unencrypted_suffix encrypted_suffix unencrypted_regex encrypted_regex unencrypted_comment_regex encrypted_comment_regex; do
    rule_value="$(yq -r ".sops.$rule // \"\"" "$secrets_file")"
    if [[ -n "$rule_value" && "$rule_value" != null ]]; then
      filter_args+=("--${rule//_/-}" "$rule_value")
      filter_count=$((filter_count + 1))
    fi
  done
  ((filter_count <= 1)) || {
    echo "Multiple mutually-exclusive SOPS filters are configured in $secrets_file." >&2
    exit 1
  }
  if [[ "$(yq -r '.sops.mac_only_encrypted // false' "$secrets_file")" == true ]]; then
    filter_args+=(--mac-only-encrypted)
  fi

  plain_user="$tmp/$user.secrets.plain.yaml"
  if env -u SOPS_AGE_KEY_FILE -u SOPS_AGE_KEY -u SOPS_AGE_KEY_CMD \
    -u SOPS_AGE_SSH_PRIVATE_KEY_FILE -u SOPS_AGE_SSH_PRIVATE_KEY_CMD \
    -u SSH_AUTH_SOCK SOPS_AGE_KEY="$physical_identity" \
    sops --config "$empty_sops_config" decrypt "$secrets_file" >"$plain_user" 2>/dev/null; then
    source_identity=physical
  else
    env -u SOPS_AGE_KEY -u SOPS_AGE_KEY_CMD \
      -u SOPS_AGE_SSH_PRIVATE_KEY_FILE -u SOPS_AGE_SSH_PRIVATE_KEY_CMD \
      SOPS_AGE_KEY_FILE="$descriptor" SSH_AUTH_SOCK="$admin_agent" \
      sops --config "$empty_sops_config" decrypt "$secrets_file" >"$plain_user" || {
      echo "Neither the physical identity nor Bitwarden can decrypt $secrets_file." >&2
      exit 1
    }
    source_identity=bitwarden
  fi
  chmod 0600 "$plain_user"

  already_physical=0
  if ((${#old_recipients[@]} == 1)) && [[ "${old_recipients[0]}" == "$physical_recipient" ]] && [[ "$source_identity" == physical ]]; then
    already_physical=1
  fi
  if ((already_physical)); then
    staged_user_file="$secrets_file"
    echo "Home Manager secrets for $user already use the physical-only recipient."
  else
    updated_user="$tmp/$user.secrets.physical.yaml"
    env -u SOPS_AGE_RECIPIENTS -u SOPS_PGP_FP -u SOPS_KMS_ARN \
      -u SOPS_GCP_KMS_IDS -u SOPS_AZURE_KEYVAULT_URLS -u SOPS_VAULT_URIS \
      sops --config "$empty_sops_config" --encrypt --age "$physical_recipient" \
      --input-type yaml --output-type yaml "${filter_args[@]}" "$plain_user" >"$updated_user"
    mapfile -t new_recipients < <(yq -r '.sops.age[].recipient' "$updated_user" | sort -u)
    ((${#new_recipients[@]} == 1)) && [[ "${new_recipients[0]}" == "$physical_recipient" ]] || {
      echo "Re-encrypted $secrets_file with an unexpected recipient set." >&2
      exit 1
    }
    env -u SOPS_AGE_KEY_FILE -u SOPS_AGE_KEY_CMD \
      -u SOPS_AGE_SSH_PRIVATE_KEY_FILE -u SOPS_AGE_SSH_PRIVATE_KEY_CMD \
      -u SSH_AUTH_SOCK SOPS_AGE_KEY="$physical_identity" \
      sops --config "$empty_sops_config" decrypt "$updated_user" >/dev/null || {
      echo "Physical identity cannot decrypt migrated $secrets_file." >&2
      exit 1
    }
    if env -u SOPS_AGE_KEY -u SOPS_AGE_KEY_CMD \
      -u SOPS_AGE_SSH_PRIVATE_KEY_FILE -u SOPS_AGE_SSH_PRIVATE_KEY_CMD \
      SOPS_AGE_KEY_FILE="$descriptor" SSH_AUTH_SOCK="$admin_agent" \
      sops --config "$empty_sops_config" decrypt "$updated_user" >/dev/null 2>&1; then
      echo "Bitwarden can still decrypt migrated $secrets_file; refusing physical-only result." >&2
      exit 1
    fi
    staged_user_file="$updated_user"
    echo "Prepared physical-only Home Manager SOPS for $user."
  fi

  physical_users+=("$user")
  physical_keys+=("$key_file")
  user_secret_sources+=("$secrets_file")
  user_secret_staged+=("$staged_user_file")
  printf '[ok] Verified %s: %s\n' "$user" "$actual_fingerprint"
done

((${#physical_users[@]} > 0)) || {
  echo "No host user is configured for physical SOPS." >&2
  exit 1
}

# The host key is optional for an already-installed host. New installation
# payloads must include it so install.sh can preserve hostAgeRecipient.
{
  if [[ -n "$host_key" ]]; then
    printf 'host:\n  ssh_host_ed25519_key: |\n'
    sed 's/^/    /' "$host_key"
  fi
  printf 'users:\n'
  for index in "${!physical_users[@]}"; do
    printf '  %s:\n    sops_ed25519: |\n' "${physical_users[$index]}"
    sed 's/^/      /' "${physical_keys[$index]}"
  done
} >"$tmp/bootstrap-secrets.yaml"
chmod 0600 "$tmp/bootstrap-secrets.yaml"

age --armor --recipient "$bw_recipient" --output "$tmp/bootstrap-secrets.age" "$tmp/bootstrap-secrets.yaml"
SSH_AUTH_SOCK="$admin_agent" age --decrypt --identity "$descriptor" --output "$tmp/bootstrap-roundtrip.yaml" "$tmp/bootstrap-secrets.age"
cmp -s "$tmp/bootstrap-secrets.yaml" "$tmp/bootstrap-roundtrip.yaml" || {
  echo "Bitwarden bootstrap envelope round-trip verification failed." >&2
  exit 1
}

# Write staged encrypted Home Manager files only after all checks have passed.
for index in "${!user_secret_sources[@]}"; do
  source_file="${user_secret_sources[$index]}"
  staged_file="${user_secret_staged[$index]}"
  if [[ "$staged_file" != "$source_file" ]]; then
    install -m 0644 "$staged_file" "$tmp/$(basename "$source_file").new"
    mv -f "$tmp/$(basename "$source_file").new" "$source_file"
    echo "[written] $source_file (physical SSH recipient only)"
  fi
done
chmod 0600 "$tmp/bootstrap-secrets.age"
ln -T -- "$tmp/bootstrap-secrets.age" "$bootstrap_out" || {
  echo "Could not create the one-time bootstrap without overwriting an existing file: $bootstrap_out" >&2
  exit 1
}

printf '\nCreated encrypted one-time bootstrap: %s\n' "$bootstrap_out"
printf 'sops_ed25519 is stored in system-secrets.yaml as a nested AGE envelope for Bitwarden.\n'
printf 'Home Manager secrets use the physical SSH recipient only; Bitwarden is not required on the installed host.\n'
if [[ -n "$host_key" ]]; then
  printf 'Payload includes the original host SSH key and supports a new installation.\n'
else
  printf 'Payload omits the host key and is intended for an already-installed host (--existing).\n'
fi
printf 'Commit and push the encrypted SOPS changes after reviewing them.\n'
printf 'Deploy to an installed host: nix run "%s#deploy-host-bootstrap" -- %s %s@HOST_IP --existing\n' "$declaration_root" "$host" "$primary_user"
if [[ -n "$host_key" ]]; then
  printf 'Deploy to a new LiveUSB: nix run "%s#deploy-host-bootstrap" -- %s nixos@LIVEUSB_IP\n' "$declaration_root" "$host"
else
  printf 'For a new installation, rerun with the original host SSH private key as the optional second argument.\n'
fi
