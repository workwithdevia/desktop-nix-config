#!/usr/bin/env bash
# Creates hosts/<name> from templates/host. It does not stage or commit files.
set -Eeuo pipefail

die() {
  echo "Error: $*" >&2
  exit 1
}
usage() {
  cat <<'USAGE'
Usage: new-host NAME --role ROLE [--role ROLE]... --compositor sway|niri
              [--compositor sway|niri] [--shell dux|gpui] --user USER
              [--profile PROFILE]... [--default-profile PROFILE]
              [--hardware hardware-configuration.nix] [--state-version 26.11]
USAGE
}

name="" user="" hardware="" state_version="26.11" default_profile=""
shell="dux"
roles=()
profiles=()
compositors=()
while (($#)); do
  case "$1" in
    -h | --help)
      usage
      exit 0
      ;;
    --role | --profile | --default-profile | --compositor | --shell | --user | --hardware | --state-version)
      (($# >= 2)) || die "missing value for $1"
      case "$1" in
        --role) roles+=("$2") ;;
        --profile) profiles+=("$2") ;;
        --default-profile) default_profile="$2" ;;
        --compositor) compositors+=("$2") ;;
        --shell) shell="$2" ;;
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
[[ -n "$name" && ${#roles[@]} -gt 0 && -n "$user" ]] || {
  usage >&2
  exit 2
}
((${#compositors[@]} > 0)) || compositors=(sway)
((${#profiles[@]} > 0)) || profiles=(Development)
[[ -n "$default_profile" ]] || default_profile="${profiles[0]}"
[[ "$shell" == "dux" || "$shell" == "gpui" ]] || die "unknown shell: $shell"

root="$(git rev-parse --show-toplevel)" || die "run this inside the repository"
cd "$root"
[[ "$name" =~ ^[a-zA-Z][a-zA-Z0-9-]*$ ]] || die "invalid host name: $name"
[[ ! -e "hosts/$name" ]] || die "hosts/$name already exists"

catalogue="$(nix --extra-experimental-features "nix-command flakes" \
  eval --json --no-write-lock-file .#lib.catalogue)" || die "cannot read the catalogue"

has() { jq -e --arg v "$2" "$1" <<<"$catalogue" >/dev/null; }
validate_choices() {
  local role profile compositor form_factors=0 default_found=0
  for role in "${roles[@]}"; do
    # shellcheck disable=SC2016
    has '.roles | has($v)' "$role" || die "unknown role: $role"
    # shellcheck disable=SC2016
    if has '.roles[$v].kind == "formFactor"' "$role"; then
      form_factors=$((form_factors + 1))
    fi
  done
  ((form_factors <= 1)) || die "only one form-factor role is allowed"
  for compositor in "${compositors[@]}"; do
    # shellcheck disable=SC2016
    has '.desktopCompositors | index($v) != null' "$compositor" || die "unknown compositor: $compositor"
  done
  # shellcheck disable=SC2016
  has '.desktopShells | index($v) != null' "$shell" || die "unknown shell: $shell"
  for profile in "${profiles[@]}"; do
    # shellcheck disable=SC2016
    has '.profiles | index($v) != null' "$profile" || die "unknown profile: $profile"
    [[ "$profile" != "$default_profile" ]] || default_found=1
  done
  ((default_found)) || die "the default profile must be one of --profile"
  ((${#compositors[@]} == $(printf '%s\n' "${compositors[@]}" | sort -u | wc -l))) || die "duplicate compositor"
}
validate_choices

[[ "$user" =~ ^[a-z_][a-z0-9_-]*$ && -f "users/$user/user.toml" ]] || die "unknown user: $user"
[[ "$state_version" =~ ^[0-9]{2}\.[0-9]{2}$ ]] || die "invalid state-version"
[[ -z "$hardware" || -r "$hardware" ]] || die "cannot read $hardware"

toml_list() {
  local out="" item
  for item in "$@"; do out+="${out:+, }\"$item\""; done
  printf '%s' "$out"
}

template="templates/host/host.toml"
[[ -f "$template" ]] || template="${NEW_HOST_TEMPLATE:?host template not found}"
mkdir -p "hosts/$name"
sed -e "s/@roles@/$(toml_list "${roles[@]}")/g" \
  -e "s/@profiles@/$(toml_list "${profiles[@]}")/g" \
  -e "s/@compositors@/$(toml_list "${compositors[@]}")/g" \
  -e "s/@shell@/$shell/g" \
  -e "s/@default@/$default_profile/g" \
  -e "s/@user@/$user/g" \
  -e "s/@stateVersion@/$state_version/g" "$template" >"hosts/$name/host.toml"
if [[ -n "$hardware" ]]; then
  cp -- "$hardware" "hosts/$name/hardware-configuration.nix"
else
  printf '# Replace with: nixos-generate-config --show-hardware-config\n{}\n' >"hosts/$name/hardware-configuration.nix"
fi

cat <<NEXT
Created hosts/$name. The flake does not see it until it is added to Git.
Before building it:
  1. Review hosts/$name/host.toml (compositors, shell, displays and keyboard).
  2. Configure hardware, disks and any host-specific features.
  3. Create hosts/$name/secrets.yaml with sops and add its rule in .sops.yaml.
  4. Add hosts/$name to Git, then run nix flake check.
NEXT
