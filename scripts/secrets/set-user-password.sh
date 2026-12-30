#!/usr/bin/env bash
# Generates a password hash and stores it encrypted with SOPS.
# The password is read from the terminal: never in arguments, files or logs.
set +x
set -Eeuo pipefail
umask 077

die() {
  echo "Error: $*" >&2
  exit 1
}
usage() {
  echo "Usage: $0 --host HOST --user USER --host-pubkey ssh_host_ed25519_key.pub" >&2
  exit 2
}

host="" user="" pubkey=""
while (($#)); do
  (($# >= 2)) || usage
  case "$1" in
    --host) host="$2" ;;
    --user) user="$2" ;;
    --host-pubkey) pubkey="$(realpath -- "$2")" ;;
    *) usage ;;
  esac
  shift 2
done
[[ -n "$host" && -n "$user" && -n "$pubkey" ]] || usage
for cmd in sops ssh-to-age mkpasswd nix git; do
  command -v "$cmd" >/dev/null || die "missing $cmd"
done

root="${DECLARATION_ROOT:-}"
if [[ -z "$root" ]]; then
  root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
  if [[ ! -f "$root/.sops.yaml" || ! -d "$root/hosts" ]]; then
    root="$(git rev-parse --show-toplevel)" || die "run this inside the declarations repository"
  fi
fi
cd "$root"
# YAML anchor of your editing key in .sops.yaml.
anchor="${SOPS_EDITOR_ANCHOR:-desktop-agent}"
if [[ -z "${SOPS_EDITOR_ANCHOR:-}" ]] && ! grep -qF "&$anchor " .sops.yaml; then
  anchor=editor
fi
[[ "$anchor" =~ ^[A-Za-z0-9_-]+$ ]] || die "invalid SOPS_EDITOR_ANCHOR"
grep -qF "&$anchor " .sops.yaml || die "no '&$anchor' key in .sops.yaml; set SOPS_EDITOR_ANCHOR"
[[ "$host" =~ ^[a-zA-Z0-9-]+$ && -f "hosts/$host/host.toml" ]] || die "unknown host: $host"
[[ "$user" =~ ^[a-z_][a-z0-9_-]*$ ]] || die "invalid user name"
users="$(TOML_FILE="$PWD/hosts/$host/host.toml" nix --extra-experimental-features nix-command eval --impure --json --expr '(builtins.fromTOML (builtins.readFile (builtins.getEnv "TOML_FILE"))).users')"
[[ "$users" == *"\"$user\""* ]] || die "$user is not in 'users' of hosts/$host/host.toml"
recipient="$(ssh-to-age -i "$pubkey")"
[[ "$recipient" =~ ^age1[0-9a-z]+$ ]] || die "invalid host public key"

file="hosts/$host/system-secrets.yaml"
identity="$HOME/.config/sops/age/nix.age-plugin-sshagent.identity"
if [[ -z "${SOPS_AGE_KEY_FILE:-}" && -r "$identity" ]]; then
  export SOPS_AGE_KEY_FILE="$identity"
fi

read -rsp "New password for $user@$host: " password </dev/tty
echo >&2
read -rsp "Repeat it: " confirm </dev/tty
echo >&2
[[ "$password" == "$confirm" ]] || die "passwords do not match"
((${#password} >= 8)) || die "use at least 8 characters"
# printf is a builtin: the password only travels through a pipe.
hash="$(printf '%s\n' "$password" | mkpasswd --method=yescrypt --stdin)"
unset password confirm
# shellcheck disable=SC2016 # literal: prefix of a yescrypt hash
[[ "$hash" == '$y$'* ]] || die "mkpasswd did not produce a yescrypt hash"

# 1. Rule in .sops.yaml: your editing key + the host key.
rule="hosts/$host/system-secrets\\.yaml\$"
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
RULE="  - path_regex: $rule" RECIPIENT="$recipient" ANCHOR="$anchor" awk '
  skip && /^  - path_regex:/ { skip = 0 }
  $0 == ENVIRON["RULE"] { skip = 1 }
  skip { next }
  { print }
  $0 == "creation_rules:" {
    print ENVIRON["RULE"]
    print "    key_groups:"
    print "      - age:"
    print "          - *" ENVIRON["ANCHOR"]
    print "          - " ENVIRON["RECIPIENT"]
  }
' .sops.yaml >"$tmp"
grep -qF "$recipient" "$tmp" || die "could not update .sops.yaml"
cat "$tmp" >.sops.yaml

# 2. Only the hash, encrypted.
if [[ -f "$file" ]]; then
  sops updatekeys --yes "$file"
  printf '"%s"' "$hash" | sops set --value-stdin "$file" "[\"users\"][\"$user\"][\"password-hash\"]"
else
  printf 'users:\n  %s:\n    password-hash: "%s"\n' "$user" "$hash" |
    sops encrypt --filename-override "$file" --input-type yaml --output-type yaml /dev/stdin >"$tmp"
  cat "$tmp" >"$file"
fi
unset hash
chmod 0644 "$file"

# 3. Host recipient, so Nix can check it during evaluation.
if grep -q '^hostAgeRecipient = ' "hosts/$host/host.toml"; then
  sed -i "s|^hostAgeRecipient = .*|hostAgeRecipient = \"$recipient\"|" "hosts/$host/host.toml"
else
  sed -i "/^stateVersion = /a hostAgeRecipient = \"$recipient\"" "hosts/$host/host.toml"
fi

# Flakes only see files tracked by git (this does not commit).
git add -- .sops.yaml "$file" "hosts/$host/host.toml"
echo "Done: $file contains the encrypted hash for $user. Review 'git diff --cached' and commit."
