#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || {
  echo "Ejecuta dentro del repositorio." >&2
  exit 1
}
cd "$ROOT"
for cmd in git nix jq; do command -v "$cmd" >/dev/null || {
  echo "Falta $cmd" >&2
  exit 1
}; done
# shellcheck source=scripts/ci/flake-inventory.sh
source "$ROOT/scripts/ci/flake-inventory.sh"
ALL=0
LIST_ONLY=0
BASE="${CI_MERGE_REQUEST_DIFF_BASE_SHA:-${CI_COMMIT_BEFORE_SHA:-}}"
HEAD="${CI_COMMIT_SHA:-HEAD}"
usage() { echo "Uso: $0 [--all] [--list-only] [--base REV --head REV]"; }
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
      echo "Opción desconocida: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
  shift
done
HOSTS_JSON="$(flake_host_names_json)"
METADATA_JSON="$(flake_host_metadata_json "$HOSTS_JSON")"
mapfile -t HOSTS < <(jq -r '.[]' <<<"$HOSTS_JSON")
declare -A SELECTED=()
GLOBAL=0
if ((ALL)); then
  GLOBAL=1
else
  if [[ -z "$BASE" || "$BASE" =~ ^0+$ ]] || ! git rev-parse --verify "${BASE}^{commit}" >/dev/null 2>&1 || ! git rev-parse --verify "${HEAD}^{commit}" >/dev/null 2>&1; then
    echo "No existe un rango Git comparable; por seguridad se construirán todos los hosts."
    GLOBAL=1
  else
    mapfile -d '' -t FILES < <(git diff --name-only -z "$BASE" "$HEAD")
    for path in "${FILES[@]}"; do
      case "$path" in
        flake.nix | flake.lock | flake/* | modules/* | pkgs/* | packages/* | patches/* | overlays/*)
          GLOBAL=1
          ;;
        hosts/*)
          host="${path#hosts/}"
          host="${host%%/*}"
          if jq -e --arg h "$host" 'index($h)!=null' <<<"$HOSTS_JSON" >/dev/null; then SELECTED["$host"]=1; else GLOBAL=1; fi
          ;;
        users/*)
          user="${path#users/}"
          user="${user%%/*}"
          for host in "${HOSTS[@]}"; do
            jq -e --arg h "$host" --arg u "$user" '(.[$h].users // [])|index($u)!=null' <<<"$METADATA_JSON" >/dev/null && SELECTED["$host"]=1
          done
          ;;
        .gitlab-ci.yml | Makefile | README.md | PROJECT_CONTEXT.md | ROADMAP.md | AGENTS.md | .editorconfig | .gitignore | prek.toml | commitlint.config.js | statix.toml | scripts/* | docs/* | .agents/* | .vscode/*) ;;
        *) GLOBAL=1 ;;
      esac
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
  echo "Sin cambios que requieran build de toplevel; los checks siguen ejecutándose."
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
  nix build --no-link --no-write-lock-file --print-build-logs ".#nixosConfigurations.${host}.config.system.build.toplevel"
done
