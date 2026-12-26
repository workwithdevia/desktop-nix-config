#!/usr/bin/env bash
set -Eeuo pipefail

# Validate the subject of every non-merge commit introduced by a Merge Request.
# Branch pipelines intentionally skip this check.

log() { printf '%s\n' "$*"; }
die() {
  log "ERROR: $*" >&2
  exit 1
}

require_commit() {
  local name="$1"
  local sha="$2"

  [[ -n "$sha" ]] || die "$name is empty."
  git cat-file -e "${sha}^{commit}" 2>/dev/null ||
    die "$name is not available in the checkout: $sha. Check GIT_DEPTH and the fetched refs."
}

resolve_parent() {
  local parent_number="$1"
  git rev-parse --verify --quiet "${PIPELINE_SHA}^${parent_number}" 2>/dev/null || true
}

if [[ -z "${CI_MERGE_REQUEST_IID:-}" ]]; then
  log "Mode: Branch pipeline"
  log
  log "✓ Message validation is only mandatory for Merge Requests."
  log "✓ Skipping commit message validation."
  exit 0
fi

command -v git >/dev/null 2>&1 || die "git is not available in PATH."

ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" ||
  die "Not running inside a Git checkout."
cd "$ROOT"

VALIDATOR="$ROOT/scripts/validate-commit-msg"
[[ -f "$VALIDATOR" && -r "$VALIDATOR" ]] ||
  die "The validator is missing or unreadable: scripts/validate-commit-msg"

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

  merged_result | merge_train)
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

      SHALLOW_REPOSITORY="$(git rev-parse --is-shallow-repository 2>/dev/null)" ||
        die "Could not determine whether the checkout is shallow."
      [[ "$SHALLOW_REPOSITORY" == "false" ]] ||
        die "The checkout is shallow and a reliable merge-base cannot be computed. Set GIT_DEPTH: '0' in the CI job."

      BASE_SHA="$(git merge-base "$TARGET_SHA" "$HEAD_SHA" 2>/dev/null)" ||
        die "Could not compute the merge-base between the target HEAD and the source HEAD."
      RANGE_SOURCE="merge-base(target HEAD, source HEAD)"
    fi
    ;;

  *)
    die "Unrecognized MR event type: $EVENT_TYPE"
    ;;
esac

require_commit "BASE_SHA ($RANGE_SOURCE)" "$BASE_SHA"
require_commit "HEAD_SHA" "$HEAD_SHA"

git merge-base --is-ancestor "$BASE_SHA" "$HEAD_SHA" 2>/dev/null ||
  die "The MR base is not an ancestor of the selected HEAD. Check the pipeline SHA variables."

log "Mode: Merge Request ($EVENT_TYPE)"
log "MR: !${CI_MERGE_REQUEST_IID}"
log "Range source: $RANGE_SOURCE"
log "Base: $BASE_SHA"
log "Head: $HEAD_SHA"
log

# Capture the exit status explicitly; process substitution would hide a
# failing git rev-list command from the main script.
if ! COMMITS_OUTPUT="$(git rev-list --reverse --no-merges "$BASE_SHA..$HEAD_SHA")"; then
  die "git rev-list could not get the MR commits."
fi

COMMITS=()
if [[ -n "$COMMITS_OUTPUT" ]]; then
  mapfile -t COMMITS <<<"$COMMITS_OUTPUT"
fi

if ((${#COMMITS[@]} == 0)); then
  log "✓ There are no non-merge commits to validate."
  exit 0
fi

TMP_MESSAGE="$(mktemp)" || die "Could not create the temporary message file."
trap 'rm -f -- "$TMP_MESSAGE"' EXIT

log "Validating ${#COMMITS[@]} commit(s) (subject only)..."
failures=0

for commit in "${COMMITS[@]}"; do
  if ! subject="$(git show -s --format=%s "$commit")"; then
    die "Could not read the subject of commit $commit."
  fi

  printf '%s\n' "$subject" >"$TMP_MESSAGE"

  log
  log "Commit: ${commit:0:12} — $subject"
  if bash "$VALIDATOR" "$TMP_MESSAGE"; then
    log "✓ Valid subject."
  else
    log "✗ Invalid commit: $commit"
    failures=$((failures + 1))
  fi
done

log
if ((failures > 0)); then
  log "ERROR: $failures of ${#COMMITS[@]} commit(s) do not follow the required format."
  exit 1
fi

log "✓ All ${#COMMITS[@]} commit(s) in the Merge Request are valid."
