#!/usr/bin/env bash
# Checks that the host PRIVATE key, on its own, decrypts every hash.
# If this fails, do not deploy: the accounts would be locked out.
set +x
set -Eeuo pipefail

die() {
  echo "Error: $*" >&2
  exit 1
}
(($# == 2)) || die "usage: $0 HOST /path/to/ssh_host_ed25519_key"
host="$1"
key="$(realpath -- "$2")"
[[ -r "$key" ]] || die "cannot read $key (missing sudo?)"
for cmd in sops ssh-to-age nix; do
  command -v "$cmd" >/dev/null || die "missing $cmd"
done
implementation_root="${IMPLEMENTATION_ROOT:-$(git rev-parse --show-toplevel)}" || die "run this inside desktop-nix-config"
implementation_root="$(git -C "$implementation_root" rev-parse --show-toplevel)" || die "invalid implementation repository: $implementation_root"
declaration_root="${DECLARATION_ROOT:-${NIX_HOSTS_ROOT:-$(dirname "$implementation_root")/desktop-nix-host}}"
declaration_root="$(realpath -e -- "$declaration_root")"
[[ -d "$declaration_root/hosts" ]] || die "missing hosts directory in declarations repository: $declaration_root"
cd "$declaration_root"
export SOPS_CONFIG="${SOPS_CONFIG:-$implementation_root/.sops.yaml}"
[[ -r "$SOPS_CONFIG" ]] || die "SOPS config not found or unreadable: $SOPS_CONFIG"

nixcmd=(nix --extra-experimental-features nix-command)
export TOML_FILE="$PWD/hosts/$host/host.toml"
recipient="$("${nixcmd[@]}" eval --impure --raw --expr '(builtins.fromTOML (builtins.readFile (builtins.getEnv "TOML_FILE"))).hostAgeRecipient')"
users="$("${nixcmd[@]}" eval --impure --raw --expr 'builtins.concatStringsSep " " (builtins.fromTOML (builtins.readFile (builtins.getEnv "TOML_FILE"))).users')"

empty="$(mktemp -d)"
trap 'rm -rf "$empty"' EXIT
age_key="$(ssh-to-age -private-key -i "$key")"
[[ "$(ssh-to-age -i "$key.pub")" == "$recipient" ]] ||
  die "$key.pub does not match the hostAgeRecipient of $host"

for user in $users; do
  hash="$(env -u SOPS_AGE_KEY_FILE -u SSH_AUTH_SOCK HOME="$empty" XDG_CONFIG_HOME="$empty" \
    SOPS_AGE_KEY="$age_key" \
    sops decrypt --extract "[\"users\"][\"$user\"][\"password-hash\"]" "hosts/$host/system-secrets.yaml")" ||
    die "the host key does not decrypt the hash of $user"
  [[ "$hash" =~ ^\$(y|6|2b)\$ ]] || die "the value for $user is not a password hash"
  echo "OK: $host can decrypt the hash of $user"
done
