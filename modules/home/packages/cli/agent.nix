# Goose + LiteLLM + MCP GitLab.
{
  pkgs,
  config,
  lib,
  ...
}: let
  models = import ./goose-models.nix;

  gitlabApiUrl = "https://gitlab.com/api/v4";
  gitlabMcpVersion = "2.3.31";

  # Se conserva el MCP en modo lectura.
  gitlabReadOnly = true;

  defaultModel = models.interactive;

  secretsText = builtins.readFile config.sops.defaultSopsFile;
  hasGitlabToken = lib.hasInfix "mcp_token:" secretsText;
  hasLiteLLMKey = lib.hasInfix "litellm-master-key:" secretsText;
  enableAgent = hasGitlabToken && hasLiteLLMKey;

  gitlabMcp = pkgs.writeShellApplication {
    name = "gitlab-mcp";
    runtimeInputs = [pkgs.nodejs];

    text = ''
      TOKEN_FILE="${config.sops.secrets."gitlab/mcp_token".path}"

      if [[ ! -r "$TOKEN_FILE" ]]; then
        echo "gitlab-mcp: no puedo leer $TOKEN_FILE" >&2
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
    runtimeInputs = [pkgs.curl];

    text = ''
      set -euo pipefail

      LITELLM_KEY_FILE="${config.sops.secrets."litellm-master-key".path}"

      if [[ ! -r "$LITELLM_KEY_FILE" ]]; then
        echo "Goose: no puedo leer la clave del gateway LiteLLM." >&2
        exit 1
      fi

      LITELLM_API_KEY="$(< "$LITELLM_KEY_FILE")"
      export LITELLM_API_KEY

      export GOOSE_PROVIDER=${models.provider}
      export LITELLM_HOST="''${LITELLM_HOST:-${models.gateway}}"
      export LITELLM_BASE_PATH="v1/chat/completions"
      export GOOSE_MODEL="''${GOOSE_MODEL:-${defaultModel}}"
      export GOOSE_MODE="''${GOOSE_MODE:-smart_approve}"
      export GOOSE_DISABLE_KEYRING=1

      sub="''${1:-session}"

      case "$sub" in
        session | s | run | r)
          if ! curl --silent --fail --max-time 2 \
            "$LITELLM_HOST/health/liveliness" >/dev/null; then
            echo "Goose: LiteLLM no está disponible." >&2
            echo "Comprueba: systemctl --user status litellm.service" >&2
            exit 1
          fi

          if [[ $# -gt 0 ]]; then
            shift
          fi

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
  sops.secrets = lib.mkIf hasGitlabToken {
    "gitlab/mcp_token" = {};
  };

  home.packages = lib.optionals enableAgent [
    gooseAgent
    gitlabMcp
  ];
}
