# Agente CLI (Goose) con OpenRouter como proveedor y el MCP de GitLab.
# - `goose` es un wrapper: carga la API key de OpenRouter desde sops y, en `session`/`run`,
#   adjunta el extension `developer` y el servidor MCP de GitLab.
# - El token de GitLab (sops: gitlab/mcp_token) nunca aparece en argumentos ni en config.
# - Solo se activa si ambos secretos existen en el secrets.yaml del host (si falta uno,
#   declararlo haría fallar la activación de sops-nix para TODOS los secretos).
{
  pkgs,
  config,
  lib,
  ...
}: let
  gitlabApiUrl = "https://gitlab.com/api/v4";
  gitlabMcpVersion = "2.3.31";
  # true => el MCP solo expone herramientas de lectura.
  gitlabReadOnly = true;
  defaultModel = (import ./goose-models.nix).interactive;

  # Los nombres de las claves son visibles en el YAML cifrado de sops.
  secretsText = builtins.readFile config.sops.defaultSopsFile;
  hasOpenRouter = lib.hasInfix "openrouter-api-key:" secretsText;
  hasGitlabToken = lib.hasInfix "mcp_token:" secretsText;
  enableAgent = hasOpenRouter && hasGitlabToken;

  gitlabMcp = pkgs.writeShellApplication {
    name = "gitlab-mcp";
    runtimeInputs = [pkgs.nodejs];
    text = ''
      TOKEN_FILE="${config.sops.secrets."gitlab/mcp_token".path}"

      if [[ ! -r "$TOKEN_FILE" ]]; then
        echo "gitlab-mcp: no puedo leer el secreto $TOKEN_FILE" >&2
        exit 1
      fi

      GITLAB_PERSONAL_ACCESS_TOKEN="$(< "$TOKEN_FILE")"
      export GITLAB_PERSONAL_ACCESS_TOKEN
      export GITLAB_API_URL="${gitlabApiUrl}"
      export GITLAB_READ_ONLY_MODE="${lib.boolToString gitlabReadOnly}"
      export USE_PIPELINE=true

      exec npx --yes @zereight/mcp-gitlab@${gitlabMcpVersion}
    '';
  };

  gooseAgent = pkgs.writeShellApplication {
    name = "goose";
    text = ''
      SECRET_FILE="${config.sops.secrets."openrouter-api-key".path}"

      if [[ ! -r "$SECRET_FILE" ]]; then
        echo "goose: no puedo leer el secreto de OpenRouter: $SECRET_FILE" >&2
        exit 1
      fi

      OPENROUTER_API_KEY="$(< "$SECRET_FILE")"
      export OPENROUTER_API_KEY
      export GOOSE_PROVIDER=openrouter
      export GOOSE_MODEL="''${GOOSE_MODEL:-${defaultModel}}"
      # smart_approve: pide confirmación en acciones con efectos (escribir, ejecutar, mutar GitLab).
      export GOOSE_MODE="''${GOOSE_MODE:-smart_approve}"
      export GOOSE_DISABLE_KEYRING=1

      sub="''${1:-session}"
      case "$sub" in
        session | s | run | r)
          if [[ $# -gt 0 ]]; then shift; fi
          exec "${pkgs.goose-cli}/bin/goose" "$sub" \
            --with-builtin developer \
            --with-extension "${gitlabMcp}/bin/gitlab-mcp" \
            "$@"
          ;;
        *)
          exec "${pkgs.goose-cli}/bin/goose" "$@"
          ;;
      esac
    '';
  };
in {
  sops.secrets = lib.mkMerge [
    (lib.mkIf hasOpenRouter {"openrouter-api-key" = {};})
    (lib.mkIf hasGitlabToken {"gitlab/mcp_token" = {};})
  ];

  home.packages = lib.optionals enableAgent [
    gooseAgent
    gitlabMcp
  ];
}
