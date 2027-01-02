#!/usr/bin/env bash
# Writes environments/defaultEnvironment into hosts/<host>/host.toml.
# Replaces the [desktop] table. It does not stage or commit files.
set -Eeuo pipefail

die() {
  echo "Error: $*" >&2
  exit 1
}
usage() {
  echo "Usage: set-environments HOST --environment NAME [--environment NAME]... [--default-environment NAME]"
  echo "Names: sway-dux niri-dux sway-gpui niri-gpui (one shell per host)"
}

host="" default=""
environments=()
while (($#)); do
  case "$1" in
    -h | --help)
      usage
      exit 0
      ;;
    --environment | --default-environment)
      (($# >= 2)) || die "missing value for $1"
      if [[ "$1" == --environment ]]; then environments+=("$2"); else default="$2"; fi
      shift 2
      ;;
    -*) die "unknown option: $1" ;;
    *)
      [[ -z "$host" ]] || die "only one host name is allowed"
      host="$1"
      shift
      ;;
  esac
done
[[ -n "$host" && ${#environments[@]} -gt 0 ]] || {
  usage >&2
  exit 2
}
[[ -n "$default" ]] || default="${environments[0]}"

list="" shells="" found=0
for name in "${environments[@]}"; do
  [[ "$name" =~ ^(sway|niri)-(dux|gpui)$ ]] || die "unknown environment: $name"
  [[ ", $list, " != *", \"$name\", "* ]] || die "duplicate environment: $name"
  [[ "$name" != "$default" ]] || found=1
  shells+="${name#*-}"$'\n'
  list+="${list:+, }\"$name\""
done
((found)) || die "the default environment must be one of --environment"
(($(printf '%s' "$shells" | sort -u | wc -l) == 1)) || die "dux and gpui cannot be mixed on one host"

file="${DECLARATION_ROOT:-.}/hosts/$host/host.toml"
[[ -f "$file" ]] || die "$file does not exist"
! grep -qE '^(environments[[:space:]]*=[[:space:]]*\[[^]]*$|desktop\.)' "$file" ||
  die "$file uses a multi-line list or dotted desktop keys: edit it by hand"

temporary="$(mktemp)"
trap 'rm -f "$temporary"' EXIT
# Drop the old selection, then add the new one before the first table.
awk -v list="$list" -v def="$default" '
  function emit() {
    printf "environments = [%s]\ndefaultEnvironment = \"%s\"\n\n", list, def
    done = 1
  }
  /^[[:space:]]*\[/ {
    skip = ($0 ~ /^[[:space:]]*\[desktop\][[:space:]]*(#.*)?$/)
    if (!done) emit()
  }
  skip { next }
  /^(environments|defaultEnvironment)[[:space:]]*=/ { next }
  { print }
  END { if (!done) emit() }
' "$file" >"$temporary"
cat "$temporary" >"$file"
echo "Updated $file. Review with git diff, then run nix flake check from the declarations repository."
