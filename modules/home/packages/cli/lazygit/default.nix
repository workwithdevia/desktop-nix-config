# LazyGit + commit generator with Pi and the LiteLLM gateway.
# Pi runs without tools, MCP, extensions or session.
{
  pkgs,
  config,
  lib,
  ...
}: let
  models = import ../pi-models.nix;
  hasSecret = name: builtins.hasAttr name config.sops.secrets;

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

  piCommitMessage = import ./commit.nix {
    inherit pkgs models litellmKeyPath piModelsConfig;
  };
  piIssue = import ./issue.nix {
    inherit pkgs models litellmKeyPath piModelsConfig;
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
            description = "Push and create an MR targeting main";

            # IMPORTANT:
            # The -o options go before the remote and the branch.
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
