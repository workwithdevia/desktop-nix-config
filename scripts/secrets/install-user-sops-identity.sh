#!/usr/bin/env bash
# physical-sops-identity-installer-v1
# Runs as the target user; never invokes sudo and never replaces another identity.
set -Eeuo pipefail
umask 077

fail() {
  local status="$1"
  shift
  printf 'ERROR: %s\n' "$*" >&2
  exit "$status"
}

verify_target_user() {
  local user="$1"
  [[ "$user" =~ ^[a-zA-Z_][a-zA-Z0-9_-]*$ ]] || fail 22 'Invalid user name.'
  local passwd_entry
  passwd_entry="$(getent passwd "$user")" || fail 22 "User $user does not exist."
  home_dir="$(printf '%s\n' "$passwd_entry" | cut -d: -f6)"
  [[ "$home_dir" == "/home/$user" && "$(id -un)" == "$user" ]] ||
    fail 22 "SSH must run as $user with home /home/$user."
  ssh_dir="$home_dir/.ssh"
  expected_persist="/persist/home/$user/.ssh"
}

verify_persistence() {
  if [[ -L "$ssh_dir" ]]; then
    local ssh_real
    ssh_real="$(realpath -e -- "$ssh_dir")" || fail 22 'Unable to resolve the .ssh symlink.'
    [[ "$ssh_real" == "$expected_persist" ]] ||
      fail 22 ".ssh symlink resolves to $ssh_real, not $expected_persist."
    persistence_description="symlink to $expected_persist"
  elif [[ -d "$ssh_dir" ]] && mountpoint -q -- "$ssh_dir"; then
    local mount_target mount_root mount_source mount_source_device mount_fstype mount_options mount_device
    local persist_target persist_root persist_source persist_source_device persist_fstype persist_options persist_device
    local persist_relative expected_mount_root

    mount_target="$(findmnt --noheadings --raw --mountpoint "$ssh_dir" --output TARGET)" ||
      fail 22 'Unable to inspect the .ssh mount target.'
    mount_root="$(findmnt --noheadings --raw --mountpoint "$ssh_dir" --output FSROOT)" ||
      fail 22 'Unable to inspect the .ssh filesystem root.'
    mount_source="$(findmnt --noheadings --raw --mountpoint "$ssh_dir" --output SOURCE)" ||
      fail 22 'Unable to inspect the .ssh mount source.'
    mount_fstype="$(findmnt --noheadings --raw --mountpoint "$ssh_dir" --output FSTYPE)" ||
      fail 22 'Unable to inspect the .ssh filesystem type.'
    mount_options="$(findmnt --noheadings --raw --mountpoint "$ssh_dir" --output OPTIONS)" ||
      fail 22 'Unable to inspect the .ssh mount options.'
    mount_device="$(findmnt --noheadings --raw --mountpoint "$ssh_dir" --output MAJ:MIN)" ||
      fail 22 'Unable to inspect the .ssh backing device.'

    persist_target="$(findmnt --noheadings --raw --target "$expected_persist" --output TARGET)" ||
      fail 22 'Unable to inspect the /persist mount target.'
    persist_root="$(findmnt --noheadings --raw --target "$expected_persist" --output FSROOT)" ||
      fail 22 'Unable to inspect the persistent filesystem root.'
    persist_source="$(findmnt --noheadings --raw --target "$expected_persist" --output SOURCE)" ||
      fail 22 'Unable to inspect the /persist mount source.'
    persist_fstype="$(findmnt --noheadings --raw --target "$expected_persist" --output FSTYPE)" ||
      fail 22 'Unable to inspect the /persist filesystem type.'
    persist_options="$(findmnt --noheadings --raw --target "$expected_persist" --output OPTIONS)" ||
      fail 22 'Unable to inspect the /persist mount options.'
    persist_device="$(findmnt --noheadings --raw --target "$expected_persist" --output MAJ:MIN)" ||
      fail 22 'Unable to inspect the /persist backing device.'

    mount_source_device="${mount_source%%\[*}"
    persist_source_device="${persist_source%%\[*}"
    persist_relative="${expected_persist#"$persist_target"}"
    expected_mount_root="${persist_root%/}${persist_relative}"
    [[ "$mount_target" == "$ssh_dir" &&
      "$persist_target" == /persist &&
      "$mount_root" == "$expected_mount_root" &&
      -n "$mount_source_device" &&
      "$mount_source_device" == "$persist_source_device" &&
      "$mount_fstype" == "$persist_fstype" &&
      "$mount_device" == "$persist_device" ]] ||
      fail 22 ".ssh is not backed by the expected /persist directory (target=$mount_target, root=$mount_root, source=$mount_source, type=$mount_fstype, device=$mount_device; persisted path target=$persist_target, root=$persist_root, source=$persist_source, type=$persist_fstype, device=$persist_device)."
    [[ ",$mount_options," == *,rw,* && ",$persist_options," == *,rw,* ]] ||
      fail 22 ".ssh and /persist must be mounted read-write (SSH options=$mount_options; /persist options=$persist_options)."
    persistence_description="Impermanence bind mount (TARGET=$mount_target, FSROOT=$mount_root, SOURCE=$mount_source, FSTYPE=$mount_fstype, OPTIONS=$mount_options)"
  else
    fail 22 "$ssh_dir is not an Impermanence mount or symlink to $expected_persist."
  fi

  [[ -d "$ssh_dir" && -O "$ssh_dir" && -w "$ssh_dir" ]] ||
    fail 22 "The current user does not own or cannot write $ssh_dir."
}

fingerprint_private_key() {
  local private_key="$1"
  local derived_public
  derived_public="$(mktemp /dev/shm/sops-key-public.XXXXXX)"
  chmod 0600 "$derived_public"
  if ! ssh-keygen -y -P '' -f "$private_key" >"$derived_public" 2>/dev/null; then
    rm -f -- "$derived_public"
    fail 21 "Unable to read an unencrypted Ed25519 private key: $private_key"
  fi
  local key_type fingerprint
  key_type="$(awk 'NR == 1 {print $1}' "$derived_public")"
  fingerprint="$(ssh-keygen -lf "$derived_public" | awk 'NR == 1 {print $2}')"
  rm -f -- "$derived_public"
  [[ "$key_type" == ssh-ed25519 && "$fingerprint" == SHA256:* ]] ||
    fail 21 'The supplied private key is not a valid Ed25519 identity.'
  printf '%s\n' "$fingerprint"
}

verify_existing_files() {
  local expected="$1"
  local key_file="$ssh_dir/sops_ed25519"
  local pub_file="$key_file.pub"
  local found_fingerprint

  key_present=0
  pub_present=0
  if [[ -e "$key_file" || -L "$key_file" ]]; then
    [[ -f "$key_file" && ! -L "$key_file" ]] || fail 21 "Refusing non-regular private-key path: $key_file"
    found_fingerprint="$(fingerprint_private_key "$key_file")"
    [[ "$found_fingerprint" == "$expected" ]] ||
      fail 21 'An existing private SOPS key has a different fingerprint; refusing to overwrite it.'
    key_present=1
  fi

  if [[ -e "$pub_file" || -L "$pub_file" ]]; then
    [[ -f "$pub_file" && ! -L "$pub_file" ]] || fail 21 "Refusing non-regular public-key path: $pub_file"
    found_fingerprint="$(ssh-keygen -lf "$pub_file" | awk 'NR == 1 {print $2}')"
    [[ "$found_fingerprint" == "$expected" ]] ||
      fail 21 'An existing public SOPS key has a different fingerprint; refusing to overwrite it.'
    pub_present=1
  fi
}

# Shared state is initialized explicitly: ShellCheck and set -u can both
# verify values populated by the validation functions below.
home_dir=''
ssh_dir=''
expected_persist=''
persistence_description=''
secure_permissions=1
key_present=0
pub_present=0

mode="${1:-}"
case "$mode" in
  check)
    [[ "$#" -eq 3 ]] || fail 2 'Usage: installer check USER FINGERPRINT'
    user="$2"
    expected="$3"
    verify_target_user "$user"
    verify_persistence
    verify_existing_files "$expected"
    [[ "$(stat -Lc %a "$ssh_dir")" == 700 ]] || secure_permissions=0
    if ((key_present == 1 && pub_present == 1)) &&
      [[ "$(stat -c %a "$ssh_dir/sops_ed25519")" == 600 ]] &&
      [[ "$(stat -c %a "$ssh_dir/sops_ed25519.pub")" == 644 ]] &&
      ((secure_permissions == 1)); then
      printf '[ok] Matching identity already exists at %s/.ssh/sops_ed25519 (%s).\n' "$home_dir" "$expected"
      printf '[ok] %s\n' "$persistence_description"
      exit 0
    fi
    exit 10
    ;;
  install)
    [[ "$#" -eq 6 ]] || fail 2 'Usage: installer install USER FINGERPRINT REMOTE_KEY REMOTE_PUB REMOTE_SCRIPT'
    user="$2"
    expected="$3"
    remote_key="$4"
    remote_pub="$5"
    remote_script="$6"
    for remote_file in "$remote_key" "$remote_pub" "$remote_script"; do
      [[ "$remote_file" == /dev/shm/nixos-sops-* ]] || fail 2 'Invalid remote temporary-file path.'
    done
    key_temp=''
    pub_temp=''
    cleanup_remote() {
      [[ -z "$key_temp" ]] || rm -f -- "$key_temp"
      [[ -z "$pub_temp" ]] || rm -f -- "$pub_temp"
      rm -f -- "$remote_key" "$remote_pub" "$remote_script"
    }
    trap cleanup_remote EXIT INT TERM

    verify_target_user "$user"
    verify_persistence
    [[ -f "$remote_key" && ! -L "$remote_key" && -f "$remote_pub" && ! -L "$remote_pub" ]] ||
      fail 21 'Transferred key files are missing or unsafe.'
    [[ "$(ssh-keygen -lf "$remote_pub" | awk 'NR == 1 {print $2}')" == "$expected" ]] ||
      fail 21 'Transferred public key fingerprint does not match the expected identity.'
    [[ "$(fingerprint_private_key "$remote_key")" == "$expected" ]] ||
      fail 21 'Transferred private key fingerprint does not match the expected identity.'

    verify_existing_files "$expected"
    key_file="$ssh_dir/sops_ed25519"
    pub_file="$key_file.pub"
    chmod 0700 "$ssh_dir"

    if ((key_present == 0)); then
      key_temp="$(mktemp "$ssh_dir/.sops_ed25519.private.XXXXXX")"
      install -m 0600 -- "$remote_key" "$key_temp"
      if ! ln -T -- "$key_temp" "$key_file" 2>/dev/null; then
        rm -f -- "$key_temp"
        key_temp=''
        [[ -f "$key_file" && ! -L "$key_file" ]] ||
          fail 21 'A non-regular private-key path appeared during installation.'
        [[ "$(fingerprint_private_key "$key_file")" == "$expected" ]] ||
          fail 21 'A different private key appeared during installation; refusing to overwrite it.'
      else
        rm -f -- "$key_temp"
        key_temp=''
      fi
    fi

    if ((pub_present == 0)); then
      pub_temp="$(mktemp "$ssh_dir/.sops_ed25519.public.XXXXXX")"
      install -m 0644 -- "$remote_pub" "$pub_temp"
      if ! ln -T -- "$pub_temp" "$pub_file" 2>/dev/null; then
        rm -f -- "$pub_temp"
        pub_temp=''
        [[ -f "$pub_file" && ! -L "$pub_file" ]] ||
          fail 21 'A non-regular public-key path appeared during installation.'
        [[ "$(ssh-keygen -lf "$pub_file" | awk 'NR == 1 {print $2}')" == "$expected" ]] ||
          fail 21 'A different public key appeared during installation; refusing to overwrite it.'
      else
        rm -f -- "$pub_temp"
        pub_temp=''
      fi
    fi

    chmod 0600 "$key_file"
    chmod 0644 "$pub_file"
    [[ "$(fingerprint_private_key "$key_file")" == "$expected" ]] || fail 21 'Post-install private-key verification failed.'
    [[ "$(ssh-keygen -lf "$pub_file" | awk 'NR == 1 {print $2}')" == "$expected" ]] || fail 21 'Post-install public-key verification failed.'
    [[ "$(stat -c %a "$key_file")" == 600 && "$(stat -c %a "$pub_file")" == 644 ]] ||
      fail 21 'SSH key permissions do not match 0600/0644.'
    printf '[ok] Installed and verified %s/.ssh/sops_ed25519 (%s).\n' "$home_dir" "$expected"
    printf '[ok] SSH-directory persistence: %s\n' "$persistence_description"
    ;;
  *)
    fail 2 'Unknown installer action. Use check or install.'
    ;;
esac
