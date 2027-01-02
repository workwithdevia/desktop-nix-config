#!/usr/bin/env bash
# Creates host declarations and Nix modules from templates/host. It does not stage or commit files.
set -Eeuo pipefail

die() {
  echo "Error: $*" >&2
  exit 1
}
usage() {
  cat <<'USAGE'
Usage: new-host NAME --role ROLE [--role ROLE]... --compositor sway|niri
              [--compositor sway|niri] [--shell dux|gpui] --user USER
              --host-age-recipient RECIPIENT
              [--profile PROFILE]... [--default-profile PROFILE]
              [--hardware hardware-configuration.nix]
              [--implementation-root /path/to/desktop-nix-config]
              [--state-version 26.11] [--apply]

Dry-run is the default. Use --apply to write the declaration and implementation.
USAGE
}

name="" user="" hardware="" host_age_recipient="" implementation_root="" state_version="26.11" default_profile="" apply=0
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
    --apply)
      apply=1
      shift
      ;;
    --dry-run)
      apply=0
      shift
      ;;
    --role | --profile | --default-profile | --compositor | --shell | --user | --hardware | --host-age-recipient | --implementation-root | --state-version)
      (($# >= 2)) || die "missing value for $1"
      case "$1" in
        --role) roles+=("$2") ;;
        --profile) profiles+=("$2") ;;
        --default-profile) default_profile="$2" ;;
        --compositor) compositors+=("$2") ;;
        --shell) shell="$2" ;;
        --user) user="$2" ;;
        --hardware) hardware="$(realpath -- "$2")" ;;
        --host-age-recipient) host_age_recipient="$2" ;;
        --implementation-root) implementation_root="$(realpath -- "$2")" ;;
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
[[ "$host_age_recipient" =~ ^age1[0-9a-z]+$ ]] ||
  die "provide --host-age-recipient from ssh-to-age for the host's public SSH key"

root="$(git rev-parse --show-toplevel)" || die "run this inside the declarations repository"
cd "$root"
[[ "$name" =~ ^[a-zA-Z][a-zA-Z0-9-]*$ ]] || die "invalid host name: $name"
[[ ! -e "hosts/$name" && ! -L "hosts/$name" ]] || die "hosts/$name already exists"
[[ -n "$implementation_root" ]] || implementation_root="$root"
implementation_root="$(git -C "$implementation_root" rev-parse --show-toplevel)" ||
  die "implementation root must be inside a Git repository"
[[ -d "$implementation_root/modules/hosts" ]] ||
  die "implementation root has no modules/hosts directory: $implementation_root"
host_module_dir="$implementation_root/modules/hosts/$name"
[[ ! -e "$host_module_dir" && ! -L "$host_module_dir" ]] || die "$host_module_dir already exists"

catalogue="$(nix --extra-experimental-features "nix-command flakes" \
  eval --json --no-write-lock-file "$implementation_root#lib.catalogue")" || die "cannot read the catalogue"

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
[[ -r "templates/host/host.toml" || -r "${NEW_HOST_TEMPLATE:-}" ]] || die "host template not found"

toml_list() {
  local out="" item
  for item in "$@"; do out+="${out:+, }\"$item\""; done
  printf '%s' "$out"
}

template="templates/host/host.toml"
[[ -f "$template" ]] || template="${NEW_HOST_TEMPLATE:?host template not found}"
declaration_dir="hosts/$name"
hardware_module="$host_module_dir/hardware-configuration.nix"

if ((! apply)); then
  cat <<DRYRUN
Dry run: no files were written.
Would create:
  $root/$declaration_dir/host.toml
  $hardware_module
Re-run with --apply to write these files.
DRYRUN
  exit 0
fi

[[ -w "$root/hosts" && -w "$implementation_root/modules/hosts" ]] ||
  die "declaration and implementation parent directories must be writable"

host_toml_tmp=""
hardware_tmp=""
cleanup() {
  [[ -z "$host_toml_tmp" ]] || rm -f -- "$host_toml_tmp"
  [[ -z "$hardware_tmp" ]] || rm -f -- "$hardware_tmp"
}
trap cleanup EXIT
host_toml_tmp="$(mktemp "hosts/.${name}.host.toml.XXXXXX")"
hardware_tmp="$(mktemp "$implementation_root/modules/hosts/.${name}.hardware-configuration.XXXXXX")"
sed -e "s/@roles@/$(toml_list "${roles[@]}")/g" \
  -e "s/@profiles@/$(toml_list "${profiles[@]}")/g" \
  -e "s/@compositors@/$(toml_list "${compositors[@]}")/g" \
  -e "s/@shell@/$shell/g" \
  -e "s/@default@/$default_profile/g" \
  -e "s/@user@/$user/g" \
  -e "s/@hostAgeRecipient@/$host_age_recipient/g" \
  -e "s/@stateVersion@/$state_version/g" "$template" >"$host_toml_tmp"
if [[ -n "$hardware" ]]; then
  cp -- "$hardware" "$hardware_tmp"
else
  printf '# Replace with: nixos-generate-config --show-hardware-config\n{}\n' >"$hardware_tmp"
fi

mkdir -- "$declaration_dir"
mkdir -- "$host_module_dir"
mv -- "$host_toml_tmp" "$declaration_dir/host.toml"
host_toml_tmp=""
mv -- "$hardware_tmp" "$hardware_module"
hardware_tmp=""

cat <<NEXT
Created host data in $declaration_dir and implementation modules in $host_module_dir.
This script does not stage or commit changes in either repository.
Before building it:
  1. Review $declaration_dir/host.toml (profiles, host-user SOPS identities,
     Dux plugins, compositors, shell, displays and keyboard).
  2. Configure hardware and disks in $host_module_dir.
  3. Create $declaration_dir/secrets.yaml with sops, using the implementation
     repository's .sops.yaml rules.
  4. Review both repositories, then run nix flake check from the declarations
     repository. Stage newly created files in both repositories before
     evaluation so the flakes see them; staging does not create a commit.
NEXT
