#!/usr/bin/env bash
set -Eeuo pipefail

# Validate the subject of every non-merge commit introduced by a Merge Request.
# Branch pipelines intentionally skip this check.

log() { printf '%s\n' "$*"; }
die() { log "ERROR: $*" >&2; exit 1; }

require_commit() {
  local name="$1"
  local sha="$2"

  [[ -n "$sha" ]] || die "$name está vacío."
  git cat-file -e "${sha}^{commit}" 2>/dev/null \
    || die "$name no está disponible en el checkout: $sha. Revisa GIT_DEPTH y los refs descargados."
}

resolve_parent() {
  local parent_number="$1"
  git rev-parse --verify --quiet "${PIPELINE_SHA}^${parent_number}" 2>/dev/null || true
}

if [[ -z "${CI_MERGE_REQUEST_IID:-}" ]]; then
  log "Mode: Branch pipeline"
  log
  log "✓ La validación de mensajes solo es obligatoria para Merge Requests."
  log "✓ Se omite la validación de mensajes de commits."
  exit 0
fi

command -v git >/dev/null 2>&1 || die "git no está disponible en PATH."

ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" \
  || die "No se está ejecutando dentro de un checkout Git."
cd "$ROOT"

VALIDATOR="$ROOT/scripts/validate-commit-msg"
[[ -f "$VALIDATOR" && -r "$VALIDATOR" ]] \
  || die "No existe o no se puede leer el validador: scripts/validate-commit-msg"

EVENT_TYPE="${CI_MERGE_REQUEST_EVENT_TYPE:-detached}"
PIPELINE_SHA="${CI_COMMIT_SHA:-}"
require_commit "CI_COMMIT_SHA" "$PIPELINE_SHA"

BASE_SHA=""
HEAD_SHA=""
RANGE_SOURCE=""

case "$EVENT_TYPE" in
  detached)
    HEAD_SHA="$PIPELINE_SHA"

    # Prefer the newer pipeline-base variable when GitLab exposes it.
    # Otherwise, DIFF_BASE_SHA is the stable base for a detached MR pipeline.
    if [[ -n "${CI_MERGE_REQUEST_PIPELINE_BASE_SHA:-}" ]]; then
      BASE_SHA="$CI_MERGE_REQUEST_PIPELINE_BASE_SHA"
      RANGE_SOURCE="CI_MERGE_REQUEST_PIPELINE_BASE_SHA"
    else
      BASE_SHA="${CI_MERGE_REQUEST_DIFF_BASE_SHA:-}"
      RANGE_SOURCE="CI_MERGE_REQUEST_DIFF_BASE_SHA"
    fi
    ;;

  merged_result|merge_train)
    # In these pipeline types CI_COMMIT_SHA is a synthetic merge commit.
    # If GitLab exposes PIPELINE_BASE_SHA, pair it with that synthetic commit:
    # this excludes commits already present on the target/train base.
    if [[ -n "${CI_MERGE_REQUEST_PIPELINE_BASE_SHA:-}" ]]; then
      BASE_SHA="$CI_MERGE_REQUEST_PIPELINE_BASE_SHA"
      HEAD_SHA="$PIPELINE_SHA"
      RANGE_SOURCE="CI_MERGE_REQUEST_PIPELINE_BASE_SHA..CI_COMMIT_SHA"
    else
      # Stable fallback: compare source HEAD with target HEAD and calculate
      # their actual common ancestor. DIFF_BASE_SHA is intentionally avoided
      # here because merged-result pipelines can include commits from other MRs.
      HEAD_SHA="${CI_MERGE_REQUEST_SOURCE_BRANCH_SHA:-}"
      TARGET_SHA="${CI_MERGE_REQUEST_TARGET_BRANCH_SHA:-}"

      if [[ -z "$HEAD_SHA" ]]; then
        HEAD_SHA="$(resolve_parent 2)"
      fi
      if [[ -z "$TARGET_SHA" ]]; then
        TARGET_SHA="$(resolve_parent 1)"
      fi

      require_commit "source HEAD" "$HEAD_SHA"
      require_commit "target HEAD" "$TARGET_SHA"

      SHALLOW_REPOSITORY="$(git rev-parse --is-shallow-repository 2>/dev/null)" \
        || die "No se pudo determinar si el checkout es shallow."
      [[ "$SHALLOW_REPOSITORY" == "false" ]] \
        || die "El checkout es shallow y no se puede calcular un merge-base fiable. Configura GIT_DEPTH: '0' en el job de CI."

      BASE_SHA="$(git merge-base "$TARGET_SHA" "$HEAD_SHA" 2>/dev/null)" \
        || die "No se pudo calcular el merge-base entre el HEAD destino y el HEAD fuente."
      RANGE_SOURCE="merge-base(target HEAD, source HEAD)"
    fi
    ;;

  *)
    die "Tipo de evento MR no reconocido: $EVENT_TYPE"
    ;;
esac

require_commit "BASE_SHA ($RANGE_SOURCE)" "$BASE_SHA"
require_commit "HEAD_SHA" "$HEAD_SHA"

git merge-base --is-ancestor "$BASE_SHA" "$HEAD_SHA" 2>/dev/null \
  || die "La base del MR no es ancestro del HEAD seleccionado. Revisa las variables SHA del pipeline."

log "Mode: Merge Request ($EVENT_TYPE)"
log "MR: !${CI_MERGE_REQUEST_IID}"
log "Range source: $RANGE_SOURCE"
log "Base: $BASE_SHA"
log "Head: $HEAD_SHA"
log

# Capture the exit status explicitly; process substitution would hide a
# failing git rev-list command from the main script.
if ! COMMITS_OUTPUT="$(git rev-list --reverse --no-merges "$BASE_SHA..$HEAD_SHA")"; then
  die "git rev-list no pudo obtener los commits del MR."
fi

COMMITS=()
if [[ -n "$COMMITS_OUTPUT" ]]; then
  mapfile -t COMMITS <<< "$COMMITS_OUTPUT"
fi

if (( ${#COMMITS[@]} == 0 )); then
  log "✓ No hay commits no-merge que validar."
  exit 0
fi

TMP_MESSAGE="$(mktemp)" || die "No se pudo crear el archivo temporal de mensaje."
trap 'rm -f -- "$TMP_MESSAGE"' EXIT

log "Validando ${#COMMITS[@]} commit(s) (solo subject)..."
failures=0

for commit in "${COMMITS[@]}"; do
  if ! subject="$(git show -s --format=%s "$commit")"; then
    die "No se pudo leer el subject del commit $commit."
  fi

  printf '%s\n' "$subject" > "$TMP_MESSAGE"

  log
  log "Commit: ${commit:0:12} — $subject"
  if bash "$VALIDATOR" "$TMP_MESSAGE"; then
    log "✓ Subject válido."
  else
    log "✗ Commit inválido: $commit"
    failures=$((failures + 1))
  fi
done

log
if (( failures > 0 )); then
  log "ERROR: $failures de ${#COMMITS[@]} commit(s) incumplen el formato requerido."
  exit 1
fi

log "✓ Todos los ${#COMMITS[@]} commit(s) del Merge Request son válidos."