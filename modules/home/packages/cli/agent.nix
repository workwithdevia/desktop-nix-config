# Pi Coding Agent + LiteLLM + GitLab MCP.
# El token GitLab solo lo lee el wrapper del proceso MCP; Pi no lo recibe.
{
  pkgs,
  config,
  lib,
  ...
}: let
  models = import ./pi-models.nix;

  gitlabApiUrl = "https://gitlab.com/api/v4";
  gitlabMcpVersion = "2.3.31";
  gitlabReadOnly = true;

  secretsText = builtins.readFile config.sops.defaultSopsFile;
  hasSecret = name: lib.hasInfix "${name}:" secretsText;

  hasGitlabToken = hasSecret "mcp_token";
  hasLiteLLMKey = hasSecret "litellm-master-key";
  hasUpstream =
    hasSecret "groq-api-key"
    || (hasSecret "cloudflare-api-key" && hasSecret "cloudflare-account-id")
    || (models.enableGeminiFreeTier && hasSecret "gemini-api-key")
    || hasSecret "openrouter-api-key";

  enablePi = hasGitlabToken && hasLiteLLMKey && hasUpstream;

  gitlabMcp = pkgs.writeShellApplication {
    name = "gitlab-mcp";
    runtimeInputs = [pkgs.nodejs];
    text = ''
      set -euo pipefail
      TOKEN_FILE="${config.sops.secrets."gitlab/mcp_token".path}"

      if [[ ! -r "$TOKEN_FILE" ]]; then
        echo "gitlab-mcp: no puedo leer el secreto $TOKEN_FILE" >&2
        exit 1
      fi

      GITLAB_PERSONAL_ACCESS_TOKEN="$(< "$TOKEN_FILE")"
      if [[ -z "$GITLAB_PERSONAL_ACCESS_TOKEN" ]]; then
        echo "gitlab-mcp: el token GitLab está vacío." >&2
        exit 1
      fi

      export GITLAB_PERSONAL_ACCESS_TOKEN
      export GITLAB_API_URL="${gitlabApiUrl}"
      export GITLAB_READ_ONLY_MODE="${lib.boolToString gitlabReadOnly}"
      export USE_PIPELINE=true

      exec npx --yes @zereight/mcp-gitlab@${gitlabMcpVersion}
    '';
  };

  litellmSecretPath = config.sops.secrets."litellm-master-key".path;

  mcpConfig = {
    "$schema" = "https://pi.dev/schemas/mcp.schema.json";
    mcpServers.gitlab = {
      command = "${gitlabMcp}/bin/gitlab-mcp";
      args = [];
      timeout = 60;
      enabled = true;
      exposure = "direct";
    };
  };
in {
  sops.secrets = lib.mkMerge [
    (lib.mkIf hasGitlabToken {
      "gitlab/mcp_token" = {};
    })
  ];

  programs.pi-coding-agent = lib.mkIf enablePi {
    enable = true;
    package = pkgs.pi-coding-agent;
    settings = {
      defaultProvider = models.provider;
      defaultModel = models.interactive;
      defaultThinkingLevel = "medium";
    };
    models.providers.${models.provider} = {
      baseUrl = "${models.gateway}/v1";
      api = "openai-completions";
      # Pi ejecuta el comando al solicitar la credencial; la clave no se
      # escribe en models.json ni se exporta globalmente al entorno.
      apiKey = "!${pkgs.coreutils}/bin/cat ${litellmSecretPath}";
      models = [
        {
          id = models.interactive;
          name = "LiteLLM failover (${models.alias})";
          contextWindow = 128000;
          maxTokens = 8192;
          input = ["text"];
        }
      ];
    };
    extraPackages = [pkgs.git pkgs.nodejs];
  };

  home.file = lib.mkIf enablePi {
    ".pi/agent/mcp.json".text = builtins.toJSON mcpConfig;
  };

  home.packages = lib.optionals enablePi [gitlabMcp];
}
