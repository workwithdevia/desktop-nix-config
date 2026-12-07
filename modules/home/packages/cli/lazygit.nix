# Lazygit + generador de mensajes de commit con Goose (OpenRouter).
# Se usa `goose` directamente (sin el wrapper de agent.nix) para no arrancar
# el MCP de GitLab, y en modo `chat` para que el modelo no pueda ejecutar nada.
{
  pkgs,
  config,
  lib,
  ...
}: let
  openrouterSecret =
    lib.attrByPath [
      "sops"
      "secrets"
      "openrouter-api-key"
      "path"
    ]
    null
    config;

  hasOpenRouterSecret = openrouterSecret != null;

  # Mismo modelo por defecto que agent.nix. Se puede cambiar al vuelo con
  # GOOSE_COMMIT_MODEL=... antes de abrir lazygit.
  defaultModel = (import ./goose-models.nix).commit;

  # Prompt (en inglés). Goose recibe este texto + la lista de archivos + el diff
  # en un único archivo de instrucciones.
  # Pide un JSON con "summary" y "description", que son los dos campos de la
  # ventana de commit de lazygit (Commit summary / Commit description).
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

  # Generador de mensajes de commit.
  gooseCommitMessage = pkgs.writeShellApplication {
    name = "lazygit-goose-commit";

    runtimeInputs = with pkgs; [
      git
      jq
      gawk
      gnused
      coreutils
      wl-clipboard
      goose-cli
    ];

    text = ''
      set -euo pipefail

      SECRET_FILE="${openrouterSecret}"
      PROMPT_FILE="${commitPromptFile}"

      # Comprobar acceso al secreto SOPS.
      if [[ ! -r "$SECRET_FILE" ]]; then
        echo "Error: no puedo leer el secreto de OpenRouter:"
        echo "$SECRET_FILE"
        exit 1
      fi

      # Cargar API key únicamente durante esta ejecución.
      export OPENROUTER_API_KEY
      OPENROUTER_API_KEY="$(< "$SECRET_FILE")"

      if [[ -z "$OPENROUTER_API_KEY" ]]; then
        echo "Error: la API key de OpenRouter está vacía."
        exit 1
      fi

      # Comprobar repositorio Git.
      if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        echo "Error: no estás dentro de un repositorio Git."
        exit 1
      fi

      # Comprobar cambios preparados.
      if git diff --cached --quiet; then
        echo "No hay cambios preparados para el commit."
        exit 1
      fi

      files="$(git diff --cached --name-only)"

      # Scope de respaldo si el modelo no lo devuelve: nombre del archivo (o de su
      # carpeta si es default.nix) cuando hay una sola unidad; si no, la carpeta
      # del primer archivo.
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

      # Archivo de instrucciones: prompt + lista de archivos + diff (acotado
      # para no reventar el contexto del modelo).
      prompt_tmp="$(mktemp)"
      trap 'rm -f "$prompt_tmp"' EXIT
      {
        cat "$PROMPT_FILE"
        printf '\n\nStaged files:\n%s\n\nDiff:\n' "$files"
        { git diff --cached --no-ext-diff --no-color | head -c 150000; } || true
      } > "$prompt_tmp"

      echo "Generando mensaje mediante Goose + OpenRouter..."

      # Goose en modo `chat`: sin herramientas, solo responde texto.
      export GOOSE_PROVIDER=openrouter
      export GOOSE_MODEL="''${GOOSE_COMMIT_MODEL:-${defaultModel}}"
      export GOOSE_MODE=chat
      export GOOSE_DISABLE_KEYRING=1

      if ! raw="$(goose run --no-session --quiet -i "$prompt_tmp")"; then
        echo "Error: Goose falló. Prueba:  goose run --help"
        exit 1
      fi

      if [[ -z "$raw" ]]; then
        echo "Error: Goose no devolvió ninguna respuesta."
        exit 1
      fi

      # Extraer el JSON de la respuesta (tolera vallas de código o texto alrededor).
      if ! json="$(
        printf '%s' "$raw" |
          jq -Rrse '
            capture("(?<json>\\{[\\s\\S]*\\})").json
            | fromjson
            | select((.summary // "") != "")
          '
      )" || [[ -z "$json" ]]; then
        echo "Error: la respuesta de Goose no es el JSON esperado:"
        echo
        printf '%s\n' "$raw"
        exit 1
      fi

      summary="$(jq -r '.summary' <<< "$json")"
      description="$(jq -r '(.description // "") | sub("^[[:space:]]+"; "")' <<< "$json")"

      # Normalizar el summary a "type(scope): description".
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

      # summary + línea en blanco + description: lazygit rellena
      # "Commit summary" y "Commit description".
      message="$summary"
      if [[ -n "$description" ]]; then
        message="$summary"$'\n\n'"$description"
      fi

      # Dejar el mensaje como "commit pendiente" de lazygit: al pulsar `c`,
      # la ventana de commit se abre ya rellena.
      git_dir="$(git rev-parse --absolute-git-dir)"
      printf '%s' "$message" > "$git_dir/LAZYGIT_PENDING_COMMIT"

      # Copiar también al portapapeles de Wayland (opcional).
      printf '%s' "$message" | wl-copy

      echo
      echo "Mensaje listo. Cierra este popup y pulsa c para abrir el commit."
      echo
      printf '%s\n' "$message"
    '';
  };

  gooseIssue = pkgs.writeShellApplication {
    name = "goose-issue";
    runtimeInputs = with pkgs; [bubblewrap coreutils gawk git glab gnugrep gnused goose-cli jq python3 wl-clipboard];
    text = ''
      export GOOSE_MODEL_PLAN="''${GOOSE_MODEL_PLAN:-${(import ./goose-models.nix).planner}}"
      export GOOSE_MODEL_IMPLEMENT="''${GOOSE_MODEL_IMPLEMENT:-${(import ./goose-models.nix).implementer}}"
      export GOOSE_MODEL_REVIEW="''${GOOSE_MODEL_REVIEW:-${(import ./goose-models.nix).reviewer}}"
      ${lib.optionalString hasOpenRouterSecret "export GOOSE_OPENROUTER_KEY_FILE=${lib.escapeShellArg openrouterSecret}"}
      ${builtins.readFile ../../../../scripts/goose-issue}
    '';
  };
in {
  programs.lazygit = {
    enable = true;

    settings = {
      customCommands = lib.optionals hasOpenRouterSecret [
        {
          # F5: Ctrl+Shift+C no sirve porque WezTerm lo captura para copiar,
          # y Ctrl+<letra> suele estar tomado por Sway ($mod = Control).
          key = "<f5>";
          context = "files";

          description = "Generate commit with Goose + OpenRouter";
          loadingText = "Generating commit message with Goose...";

          command = "${gooseCommitMessage}/bin/lazygit-goose-commit";

          output = "popup";
          outputTitle = "Goose + OpenRouter";
        }
      ];
    };
  };

  home.packages = [
    pkgs.wl-clipboard
    pkgs.glab
    pkgs.bubblewrap
    gooseIssue
  ];
}
