#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || {
  echo "Run this inside the repository." >&2
  exit 1
}
cd "$ROOT"
for cmd in git nix jq; do command -v "$cmd" >/dev/null || {
  echo "Missing $cmd" >&2
  exit 1
}; done
# shellcheck source=scripts/ci/flake-inventory.sh
source "$ROOT/scripts/ci/flake-inventory.sh"
ALL=0
LIST_ONLY=0
BASE="${CI_MERGE_REQUEST_DIFF_BASE_SHA:-${CI_COMMIT_BEFORE_SHA:-}}"
HEAD="${CI_COMMIT_SHA:-HEAD}"
usage() { echo "Usage: $0 [--all] [--list-only] [--base REV --head REV]"; }
while (($#)); do
  case "$1" in
    --all) ALL=1 ;;
    --list-only) LIST_ONLY=1 ;;
    --base)
      (($# >= 2)) || {
        usage >&2
        exit 2
      }
      BASE="$2"
      shift
      ;;
    --head)
      (($# >= 2)) || {
        usage >&2
        exit 2
      }
      HEAD="$2"
      shift
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
  shift
done
HOSTS_JSON="$(flake_host_names_json)"
METADATA_JSON="$(flake_host_metadata_json)"
mapfile -t HOSTS < <(jq -r '.[]' <<<"$HOSTS_JSON")
declare -A SELECTED=()
GLOBAL=0

select_path() {
  local repository="$1" path="$2" host user
  case "$repository:$path" in
    implementation:flake.nix | implementation:flake.lock | implementation:flake/* | implementation:modules/* | implementation:packages/* | implementation:overlays/*)
      GLOBAL=1
      ;;
    declarations:flake.nix | declarations:flake.lock | declarations:identities/*)
      GLOBAL=1
      ;;
    implementation:README.md | implementation:PROJECT_CONTEXT.md | implementation:ROADMAP.md | implementation:AGENTS.md | implementation:Makefile | implementation:scripts/* | implementation:docs/* | implementation:.gitlab-ci.yml)
      ;;
    declarations:README.md | declarations:*.md | declarations:docs/* | declarations:.gitignore | declarations:.gitattributes)
      ;;
    declarations:hosts/*)
      host="${path#hosts/}"
      host="${host%%/*}"
      if jq -e --arg h "$host" 'index($h)!=null' <<<"$HOSTS_JSON" >/dev/null; then
        SELECTED["$host"]=1
      else
        GLOBAL=1
      fi
      ;;
    declarations:users/_*)
      GLOBAL=1
      ;;
    declarations:users/*)
      user="${path#users/}"
      user="${user%%/*}"
      for host in "${HOSTS[@]}"; do
        jq -e --arg h "$host" --arg u "$user" '(.[$h].users // [])|index($u)!=null' <<<"$METADATA_JSON" >/dev/null &&
          SELECTED["$host"]=1
      done
      ;;
    *)
      GLOBAL=1
      ;;
  esac
}

if ((ALL)); then
  GLOBAL=1
else
  declarations_root="$(flake_inventory_root)"
  core_range=0
  declarations_range=0
  if [[ -e "$declarations_root/.git" && -n "$BASE" && ! "$BASE" =~ ^0+$ ]] &&
    git -C "$ROOT" rev-parse --verify "${BASE}^{commit}" >/dev/null 2>&1 &&
    git -C "$ROOT" rev-parse --verify "${HEAD}^{commit}" >/dev/null 2>&1; then
    core_range=1
  fi
  if [[ -n "$BASE" && ! "$BASE" =~ ^0+$ ]] &&
    git -C "$declarations_root" rev-parse --verify "${BASE}^{commit}" >/dev/null 2>&1 &&
    git -C "$declarations_root" rev-parse --verify "${HEAD}^{commit}" >/dev/null 2>&1; then
    declarations_range=1
  fi
  if ((core_range == 0 && declarations_range == 0)); then
    echo "There is no comparable Git range; building all hosts to be safe."
    GLOBAL=1
  fi
  if ((core_range)); then
    mapfile -d '' -t FILES < <(git -C "$ROOT" diff --name-only -z "$BASE" "$HEAD")
    for path in "${FILES[@]}"; do
      select_path implementation "$path"
    done
  fi
  if ((declarations_range)); then
    mapfile -d '' -t FILES < <(git -C "$declarations_root" diff --name-only -z "$BASE" "$HEAD")
    for path in "${FILES[@]}"; do
      select_path declarations "$path"
    done
  fi
fi
if ((GLOBAL)); then
  SELECTED=()
  for host in "${HOSTS[@]}"; do SELECTED["$host"]=1; done
fi
AFFECTED=()
for host in "${HOSTS[@]}"; do [[ -n "${SELECTED[$host]:-}" ]] && AFFECTED+=("$host"); done
if ((${#AFFECTED[@]} == 0)); then
  echo "No changes require a toplevel build; checks still run."
  exit 0
fi
echo "Hosts afectados: ${AFFECTED[*]}"
if ((LIST_ONLY)); then
  printf '%s\n' "${AFFECTED[@]}"
  exit 0
fi
# Serial execution limits peak RAM on the local runner.
for host in "${AFFECTED[@]}"; do
  echo "========== BUILD: $host =========="
  nix_args=()
  if [[ -n "${IMPLEMENTATION_ROOT:-}" ]]; then
    nix_args+=(--override-input desktop-nix-config "path:$IMPLEMENTATION_ROOT")
  fi
  nix build "${nix_args[@]}" --no-link --no-write-lock-file --print-build-logs \
    "$(flake_inventory_root)#nixosConfigurations.${host}.config.system.build.toplevel"
done
