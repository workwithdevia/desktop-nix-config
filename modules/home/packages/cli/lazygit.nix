# LazyGit + generador de commits con Pi y el gateway LiteLLM.
# Pi se ejecuta sin herramientas, sin MCP, sin extensiones y sin sesión.
{
  pkgs,
  config,
  lib,
  ...
}: let
  models = import ./pi-models.nix;
  secretsText = builtins.readFile config.sops.defaultSopsFile;
  hasSecret = name: lib.hasInfix "${name}:" secretsText;

  litellmKeyPath =
    lib.attrByPath
    ["sops" "secrets" "litellm-master-key" "path"]
    "/run/litellm/not-configured"
    config;

  hasUpstream =
    hasSecret "groq-api-key"
    || (hasSecret "cloudflare-api-key" && hasSecret "cloudflare-account-id")
    || (models.enableGeminiFreeTier && hasSecret "gemini-api-key")
    || hasSecret "openrouter-api-key";

  hasLiteLLMProvider =
    hasUpstream
    && litellmKeyPath != "/run/litellm/not-configured";

  piModelsConfig = pkgs.writeText "pi-lazygit-models.json" (
    builtins.toJSON {
      "$schema" = "https://pi.dev/schemas/models.schema.json";

      providers.${models.provider} = {
        baseUrl = "${models.gateway}/v1";
        api = "openai-completions";
        apiKey = "$LITELLM_API_KEY";

        models = [
          {
            id = models.commit;
            name = "LiteLLM failover (${models.alias})";
            contextWindow = 128000;
            maxTokens = 8192;
            input = ["text"];
          }
        ];
      };
    }
  );

  commitPromptFile = pkgs.writeText "lazygit-pi-commit-system.md" ''
    You are an expert at writing Git commit messages.
    Analyze ONLY the staged changes included in the user prompt (a list of
    staged files followed by the diff) and write one message following
    Conventional Commits.

    The output must be a JSON object with exactly two string keys:
    1. "summary": one line in the form "type(scope): description".
       - type: feat, fix, refactor, docs, style, test, chore, perf, build or ci.
       - scope: REQUIRED; lowercase kebab-case, derived from staged paths.
       - description: imperative mood, lowercase, no trailing period.
       - The complete summary must be at most 72 characters.
    2. "description": short body using "- " bullet points, wrapped at 72
       characters. Use an empty string when the summary is sufficient.

    Rules:
    - Write everything in English.
    - Do not invent changes absent from the staged diff.
    - Do not run commands, modify files, or perform Git operations.
    - Return ONLY valid JSON: no Markdown, fences, or surrounding text.
    - Escape line breaks inside JSON strings as \n.

    Example:
    {"summary":"feat(lazygit): add commit generator","description":"- describe the change"}
  '';

  piCommitMessage = pkgs.writeShellApplication {
    name = "lazygit-pi-commit";

    runtimeInputs = with pkgs; [
      git
      jq
      gawk
      gnused
      coreutils
      curl
      wl-clipboard
      pi-coding-agent
    ];

    text = ''
      set -euo pipefail

      LITELLM_KEY_FILE="${litellmKeyPath}"

      if [[ ! -r "$LITELLM_KEY_FILE" ]]; then
        echo "LazyGit: cannot read LiteLLM key." >&2
        exit 1
      fi

      LITELLM_API_KEY="$(< "$LITELLM_KEY_FILE")"

      if [[ -z "$LITELLM_API_KEY" ]]; then
        echo "LazyGit: LiteLLM key is empty." >&2
        exit 1
      fi

      export LITELLM_API_KEY

      PROMPT_FILE="${commitPromptFile}"
      MODELS_FILE="${piModelsConfig}"
      LITELLM_HOST="${models.gateway}"
      PI_MODEL="''${PI_COMMIT_MODEL:-${models.commit}}"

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

      if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        echo "Error: not inside a Git repository." >&2
        exit 1
      fi

      if git diff --cached --quiet; then
        echo "No staged changes to commit." >&2
        exit 1
      fi

      files="$(git diff --cached --name-only)"

      fallback_scope="$(
        printf '%s\n' "$files" | awk -F/ '
          {
            unit = $NF
            sub(/\.[^.]*$/, "", unit)

            if (unit == "default" && NF > 1)
              unit = $(NF - 1)

            units[unit] = 1

            if (first == "") {
              first = unit
              parent = (NF > 1 ? $(NF - 1) : unit)
            }
          }

          END {
            n = 0
            for (u in units)
              n++

            print (n == 1 ? first : parent)
          }
        ' | tr '[:upper:]_ ' '[:lower:]--'
      )"

      fallback_scope="''${fallback_scope:-repo}"

      prompt_tmp="$(mktemp)"
      pi_home="$(mktemp -d)"

      cleanup() {
        rm -f "$prompt_tmp"
        rm -rf "$pi_home"
      }

      trap cleanup EXIT

      mkdir -p \
        "$pi_home/agent" \
        "$pi_home/home" \
        "$pi_home/cache" \
        "$pi_home/config" \
        "$pi_home/data"

      install -m 600 "$MODELS_FILE" "$pi_home/agent/models.json"

      {
        printf 'Staged files:\n%s\n\nDiff:\n' "$files"
        {
          git diff --cached --no-ext-diff --no-color | head -c 150000
        } || true
      } > "$prompt_tmp"

      echo "Generating commit message with Pi + LiteLLM (no tools)..."

      if ! raw="$(
        HOME="$pi_home/home" \
        XDG_CONFIG_HOME="$pi_home/config" \
        XDG_DATA_HOME="$pi_home/data" \
        XDG_CACHE_HOME="$pi_home/cache" \
        "${pkgs.pi-coding-agent}/bin/pi" \
          --agent-dir "$pi_home/agent" \
          --no-session \
          --no-extensions \
          --no-mcp \
          --no-tools \
          --provider "${models.provider}" \
          --model "$PI_MODEL" \
          --append-system-prompt "$PROMPT_FILE" \
          --print "@$prompt_tmp"
      )"; then
        echo "Error: Pi failed during generation." >&2
        exit 1
      fi

      if [[ -z "$raw" ]]; then
        echo "Error: Pi returned an empty response." >&2
        exit 1
      fi

      if ! json="$(
        printf '%s' "$raw" |
          jq -Rrse '
            capture("(?<json>\\{[\\s\\S]*\\})").json
            | fromjson
            | select(
                (.summary | type) == "string"
                and (.summary | length) > 0
              )
          '
      )" || [[ -z "$json" ]]; then
        echo "Error: Pi did not return the expected JSON:" >&2
        printf '%s\n' "$raw" >&2
        exit 1
      fi

      summary="$(jq -r '.summary' <<< "$json")"

      description="$(
        jq -r '(.description // "") | sub("^[[:space:]]+"; "")' <<< "$json"
      )"

      summary="$(
        printf '%s' "$summary" |
          tr -d '\n' |
          sed -E 's/[[:space:]]+$//; s/\.$//'
      )"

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

      message="$summary"

      if [[ -n "$description" ]]; then
        message="$summary"$'\n\n'"$description"
      fi

      git_dir="$(git rev-parse --absolute-git-dir)"

      printf '%s' "$message" > "$git_dir/LAZYGIT_PENDING_COMMIT"

      if command -v wl-copy >/dev/null 2>&1; then
        printf '%s' "$message" | wl-copy || true
      fi

      echo
      echo "Message ready. Close this popup and press c to open the commit."
      echo
      printf '%s\n' "$message"
    '';
  };

  piIssue = pkgs.writeShellApplication {
    name = "pi-issue";

    runtimeInputs = with pkgs; [
      bubblewrap
      coreutils
      curl
      gawk
      git
      glab
      gnugrep
      gnused
      jq
      nix
      python3
      pi-coding-agent
      ripgrep
      statix
      wl-clipboard
    ];

    text = ''
      set -euo pipefail

      LITELLM_KEY_FILE="${litellmKeyPath}"

      if [[ ! -r "$LITELLM_KEY_FILE" ]]; then
        echo "pi-issue: cannot read LiteLLM key." >&2
        exit 1
      fi

      LITELLM_API_KEY="$(< "$LITELLM_KEY_FILE")"

      if [[ -z "$LITELLM_API_KEY" ]]; then
        echo "pi-issue: LiteLLM key is empty." >&2
        exit 1
      fi

      export LITELLM_API_KEY
      export LITELLM_HOST="''${LITELLM_HOST:-${models.gateway}}"
      export PI_BIN="${pkgs.pi-coding-agent}/bin/pi"

      PI_MODELS_FILE="$(mktemp)"
      chmod 600 "$PI_MODELS_FILE"

      jq --arg base "''${LITELLM_HOST%/}/v1" \
        '.providers.litellm.baseUrl = $base' \
        "${piModelsConfig}" > "$PI_MODELS_FILE"

      export PI_MODELS_FILE

      trap 'rm -f "$PI_MODELS_FILE"' EXIT

      export PI_PROMPT_DIR="${../../../../scripts/pi-prompts}"
      export PI_MODEL_PLAN="''${PI_MODEL_PLAN:-${models.planner}}"
      export PI_MODEL_IMPLEMENT="''${PI_MODEL_IMPLEMENT:-${models.implementer}}"
      export PI_MODEL_REVIEW="''${PI_MODEL_REVIEW:-${models.reviewer}}"

      ${builtins.readFile ../../../../scripts/pi-issue}
    '';
  };
in {
  programs.lazygit = {
    enable = true;

    settings = {
      customCommands =
        [
          {
            key = "<f4>";
            context = "localBranches";
            description = "Push y crear MR hacia main";

            # IMPORTANTE:
            # Las opciones -o van antes del remoto y la rama.
            command = "git push -u -o merge_request.create -o merge_request.target=main origin {{.SelectedLocalBranch.Name | quote}}";

            output = "terminal";
          }
        ]
        ++ lib.optionals hasLiteLLMProvider [
          {
            key = "<f5>";
            context = "files";
            description = "Generate commit with Pi + LiteLLM";
            loadingText = "Generating commit message with Pi + LiteLLM...";
            command = "${piCommitMessage}/bin/lazygit-pi-commit";
            output = "popup";
            outputTitle = "Pi + LiteLLM";
          }
        ];
    };
  };

  home.packages =
    [
      pkgs.wl-clipboard
      pkgs.glab
      pkgs.bubblewrap
      pkgs.gh
    ]
    ++ lib.optionals hasLiteLLMProvider [
      piIssue
    ];
}
