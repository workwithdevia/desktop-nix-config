# Lazygit + commit message generator with Goose and LiteLLM.
# Uses `goose` directly (without the agent.nix wrapper) to avoid starting
# the GitLab MCP, and runs headless without extensions so the model cannot execute anything.
{
  pkgs,
  config,
  lib,
  ...
}: let
  models = import ./goose-models.nix;

  litellmKeyPath =
    lib.attrByPath [
      "sops"
      "secrets"
      "litellm-master-key"
      "path"
    ] "/run/litellm/not-configured"
    config;

  hasLiteLLMProvider =
    lib.any
    (name: builtins.hasAttr name config.sops.secrets)
    ["groq-api-key" "cloudflare-api-key" "gemini-api-key"]
    && litellmKeyPath != "/run/litellm/not-configured";

  # Same logical alias as Goose.
  defaultModel = models.commit;

  # Prompt. Goose receives this text + the file list + the diff
  # in a single instructions file.
  # Requests a JSON object with "summary" and "description", matching the two
  # fields in lazygit's commit window (Commit summary / Commit description).
  commitPromptFile = pkgs.writeText "lazygit-commit-prompt.txt" ''
    You are an expert at writing Git commit messages.

    Analyze ONLY the staged changes included at the end of this message (a list
    of staged files followed by the diff) and write a single commit message for
    them, following Conventional Commits.

    The commit message has two parts:

    1. "summary": one single line in the exact form "type(scope): description".
      - type: feat, fix, refactor, docs, style, test, chore, perf, build or ci.
      - scope: REQUIRED. A short lowercase kebab-case name of the module or
        component that was touched (examples: lazygit, sway, sops, laptop,
        keyring, profiles). Choose it from the staged file list. Never omit it.
      - description: imperative mood, lowercase, no trailing period.
      - The whole line must be at most 72 characters.

    2. "description": the body of the commit.
      - Explain what changed and why, as short "- " bullet points.
      - Wrap lines at 72 characters.
      - Use an empty string if the summary is enough.

    Rules:
    - Write everything in English.
    - Do not invent changes that are not in the diff.
    - Do not run commands, do not modify files and do not perform Git operations.

    Output format:
    Reply with ONLY a valid JSON object: no Markdown, no code fences and no
    text before or after it. It must have exactly the two string keys
    "summary" and "description". Escape line breaks inside the strings as \n.

    {"summary": "feat(lazygit): add commit generator", "description": "- <what changed and why>\n- <another point>"}
  '';

  # Commit message generator.
  gooseCommitMessage = pkgs.writeShellApplication {
    name = "lazygit-goose-commit";

    runtimeInputs = with pkgs; [
      git
      jq
      gawk
      gnused
      coreutils
      curl
      wl-clipboard
      goose-cli
    ];

    text = ''
            set -euo pipefail

            LITELLM_KEY_FILE="${litellmKeyPath}"

            if [[ ! -r "$LITELLM_KEY_FILE" ]]; then
              echo "LazyGit: cannot read LiteLLM key." >&2
              exit 1
            fi

            LITELLM_API_KEY="$(< "$LITELLM_KEY_FILE")"
            export LITELLM_API_KEY

            PROMPT_FILE="${commitPromptFile}"
            LITELLM_HOST="${models.gateway}"

            # Wait for the local gateway.
            ready=0
            for _ in {1..30}; do
              if curl --silent --fail --max-time 2 \
                "$LITELLM_HOST/health/liveliness" >/dev/null; then
                ready=1
                break
              fi
              sleep 1
            done

            if [[ "$ready" != 1 ]]; then
              echo "LiteLLM is not available at $LITELLM_HOST" >&2
              exit 1
            fi

            # Check Git repository.
            if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
              echo "Error: not inside a Git repository."
              exit 1
            fi

            # Check staged changes.
            if git diff --cached --quiet; then
              echo "No staged changes to commit."
              exit 1
            fi

            files="$(git diff --cached --name-only)"

            # Fallback scope if the model omits it: filename (or its parent directory
            # if default.nix) when a single unit is touched; otherwise, the directory
            # of the first file.
            # shellcheck disable=SC2016
            fallback_scope="$(
              printf '%s\n' "$files" | awk -F/ '
                {
                  unit = $NF
                  sub(/\.[^.]*$/, "", unit)
                  if (unit == "default" && NF > 1) unit = $(NF - 1)
                  units[unit] = 1
                  if (first == "") {
                    first = unit
                    parent = (NF > 1 ? $(NF - 1) : unit)
                  }
                }
                END {
                  n = 0
                  for (u in units) n++
                  print (n == 1 ? first : parent)
                }' | tr '[:upper:]_ ' '[:lower:]--'
            )"
            fallback_scope="''${fallback_scope:-repo}"

            # Instructions file: prompt + file list + diff (capped
            # to avoid overflowing the model context).
            prompt_tmp="$(mktemp)"
            goose_home="$(mktemp -d)"
            trap 'rm -f "$prompt_tmp"; rm -rf "$goose_home"' EXIT
            {
              cat "$PROMPT_FILE"
              printf '\n\nStaged files:\n%s\n\nDiff:\n' "$files"
              { git diff --cached --no-ext-diff --no-color | head -c 150000; } || true
            } > "$prompt_tmp"

            # Headless Goose requires auto mode.
            # Temporary profile without extensions: the generator only outputs text.
            mkdir -p "$goose_home/.config/goose"
            mkdir -p "$goose_home/.local/share"

            cat > "$goose_home/.config/goose/config.yaml" <<'GOOSE_CONFIG'
      GOOSE_MODE: auto
      extensions: {}
      GOOSE_CONFIG

            export GOOSE_PROVIDER=litellm
            export LITELLM_HOST="${models.gateway}"
            export LITELLM_BASE_PATH="v1/chat/completions"
            export GOOSE_MODEL="''${GOOSE_COMMIT_MODEL:-${defaultModel}}"
            export GOOSE_DISABLE_KEYRING=1

            echo "Generating commit message with Goose + LiteLLM (headless, no tools)..."

            if ! raw="$(
              HOME="$goose_home" \
              XDG_CONFIG_HOME="$goose_home/.config" \
              XDG_DATA_HOME="$goose_home/.local/share" \
              GOOSE_MODE=auto \
              "${pkgs.goose-cli}/bin/goose" run --no-session --quiet -i "$prompt_tmp"
            )"; then
              echo "Error: Goose failed during generation."
              exit 1
            fi

            if [[ -z "$raw" ]]; then
              echo "Error: Goose returned an empty response."
              exit 1
            fi

            # Extract JSON from the response (tolerates code fences or surrounding text).
            if ! json="$(
              printf '%s' "$raw" |
                jq -Rrse '
                  capture("(?<json>\\{[\\s\\S]*\\})").json
                  | fromjson
                  | select((.summary // "") != "")
                '
            )" || [[ -z "$json" ]]; then
              echo "Error: Goose did not return the expected JSON:"
              echo
              printf '%s\n' "$raw"
              exit 1
            fi

            summary="$(jq -r '.summary' <<< "$json")"
            description="$(jq -r '(.description // "") | sub("^[[:space:]]+"; "")' <<< "$json")"

            # Normalize summary to "type(scope): description".
            summary="$(printf '%s' "$summary" | tr -d '\n' | sed -E 's/[[:space:]]+$//; s/\.$//')"
            re_scoped='^[a-z]+\([^)]+\): .+'
            re_bare='^([a-z]+): (.+)'

            if [[ "$summary" =~ $re_scoped ]]; then
              :
            elif [[ "$summary" =~ $re_bare ]]; then
              summary="''${BASH_REMATCH[1]}($fallback_scope): ''${BASH_REMATCH[2]}"
            else
              summary="chore($fallback_scope): $summary"
            fi
            summary="$(printf '%.72s' "$summary")"

            # summary + blank line + description: lazygit populates
            # "Commit summary" and "Commit description".
            message="$summary"
            if [[ -n "$description" ]]; then
              message="$summary"$'\n\n'"$description"
            fi

            # Save message as lazygit's pending commit: pressing `c`
            # opens the commit window pre-filled.
            git_dir="$(git rev-parse --absolute-git-dir)"
            printf '%s' "$message" > "$git_dir/LAZYGIT_PENDING_COMMIT"

            # Also copy to the Wayland clipboard (optional).
            printf '%s' "$message" | wl-copy

            echo
            echo "Message ready. Close this popup and press c to open the commit."
            echo
            printf '%s\n' "$message"
    '';
  };

  gooseIssue = pkgs.writeShellApplication {
    name = "goose-issue";
    runtimeInputs = with pkgs; [bubblewrap coreutils curl gawk git glab gnugrep gnused goose-cli jq python3 wl-clipboard];
    text = ''
      LITELLM_KEY_FILE="${litellmKeyPath}"

      if [[ ! -r "$LITELLM_KEY_FILE" ]]; then
        echo "goose-issue: cannot read LiteLLM key." >&2
        exit 1
      fi

      LITELLM_API_KEY="$(< "$LITELLM_KEY_FILE")"
      export LITELLM_API_KEY

      export GOOSE_PROVIDER="${models.provider}"
      export LITELLM_HOST="${models.gateway}"
      export LITELLM_BASE_PATH="v1/chat/completions"
      export GOOSE_DISABLE_KEYRING=1

      export GOOSE_MODEL_PLAN="''${GOOSE_MODEL_PLAN:-${models.planner}}"
      export GOOSE_MODEL_IMPLEMENT="''${GOOSE_MODEL_IMPLEMENT:-${models.implementer}}"
      export GOOSE_MODEL_REVIEW="''${GOOSE_MODEL_REVIEW:-${models.reviewer}}"

      ${builtins.readFile ../../../../scripts/goose-issue}
    '';
  };
in {
  programs.lazygit = {
    enable = true;

    settings = {
      customCommands = lib.optionals hasLiteLLMProvider [
        {
          # F5: Ctrl+Shift+C does not work because WezTerm captures it for copy,
          # and Ctrl+<letter> is usually taken by Sway ($mod = Control).
          key = "<f5>";
          context = "files";

          description = "Generate commit with Goose + LiteLLM";
          loadingText = "Generating commit message with Goose + LiteLLM...";

          command = "${gooseCommitMessage}/bin/lazygit-goose-commit";

          output = "popup";
          outputTitle = "Goose + LiteLLM";
        }
      ];
    };
  };

  home.packages =
    [
      pkgs.wl-clipboard
      pkgs.glab
      pkgs.bubblewrap
    ]
    ++ lib.optionals hasLiteLLMProvider [
      gooseIssue
    ];
}
