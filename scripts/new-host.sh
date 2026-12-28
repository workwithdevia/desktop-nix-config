#!/usr/bin/env bash
# Creates hosts/<name> from templates/host. It does not 'git add' or commit.
set -Eeuo pipefail

die() {
  echo "Error: $*" >&2
  exit 1
}
usage() {
  cat <<'USAGE'
Usage: new-host NAME --role ROLE [--role ROLE]... --desktop COMPOSITION --user USER
              [--hardware hardware-configuration.nix] [--state-version 26.11]
USAGE
}

name="" desktop="" user="" hardware="" state_version="26.11"
roles=()
while (($#)); do
  case "$1" in
    -h | --help)
      usage
      exit 0
      ;;
    --role | --desktop | --user | --hardware | --state-version)
      (($# >= 2)) || die "missing value for $1"
      case "$1" in
        --role) roles+=("$2") ;;
        --desktop) desktop="$2" ;;
        --user) user="$2" ;;
        --hardware) hardware="$(realpath -- "$2")" ;;
        --state-version) state_version="$2" ;;
      esac
      shift 2
      ;;
    -*) die "unknown option: $1" ;;
    *)
      [[ -z "$name" ]] || die "only one host name is allowed"
      name="$1"
      shift
      ;;
  esac
done
[[ -n "$name" && ${#roles[@]} -gt 0 && -n "$desktop" && -n "$user" ]] || {
  usage >&2
  exit 2
}

root="$(git rev-parse --show-toplevel)" || die "run this inside the repository"
cd "$root"
[[ "$name" =~ ^[a-zA-Z][a-zA-Z0-9-]*$ ]] || die "invalid host name: $name"
[[ ! -e "hosts/$name" ]] || die "hosts/$name already exists"

form_factors=0
list=""
for role in "${roles[@]}"; do
  file="modules/roles/$role/default.nix"
  [[ "$role" != common && "$role" =~ ^[a-z0-9-]+$ && -f "$file" ]] || die "unknown role: $role"
  if [[ "$(<"$file")" == *'kind = "formFactor"'* ]]; then
    form_factors=$((form_factors + 1))
  fi
  list+="${list:+, }\"$role\""
done
((form_factors <= 1)) || die "only one form-factor role is allowed"

[[ "$desktop" =~ ^[a-z0-9-]+$ && -f "modules/desktop/compositions/$desktop/default.nix" ]] || die "unknown composition: $desktop"
[[ "$user" =~ ^[a-z_][a-z0-9_-]*$ && -f "users/$user/user.toml" ]] || die "unknown user: $user"
[[ "$state_version" =~ ^[0-9]{2}\.[0-9]{2}$ ]] || die "invalid state-version"
[[ -z "$hardware" || -r "$hardware" ]] || die "cannot read $hardware"

mkdir "hosts/$name"
sed -e "s/@roles@/$list/g" -e "s/@desktop@/$desktop/g" -e "s/@user@/$user/g" \
  -e "s/@stateVersion@/$state_version/g" templates/host/host.toml >"hosts/$name/host.toml"
if [[ -n "$hardware" ]]; then
  cp -- "$hardware" "hosts/$name/hardware-configuration.nix"
else
  printf '# Replace with: nixos-generate-config --show-hardware-config\n{}\n' >"hosts/$name/hardware-configuration.nix"
fi

cat <<NEXT
Created hosts/$name. The flake does not see it until you 'git add' it.
Before adding it:
  1. Hardware and disks: / and /persist (with neededForBoot); disko/ is optional.
  2. Monitors, keyboard, profiles and features in hosts/$name/host.toml.
  3. Create hosts/$name/secrets.yaml with sops (add its rule in .sops.yaml).
  4. git add hosts/$name
  5. scripts/secrets/set-user-password.sh --host $name --user $user --host-pubkey <key.pub>
  6. make persistence-update && git add hosts/$name/persisted-paths.json
NEXT
