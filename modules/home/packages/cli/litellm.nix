# Gateway local LiteLLM para Pi Coding Agent.
#
# Failover gratuito, conservando el orden original:
# 1. GroqCloud
# 2. Cloudflare Workers AI
# 3. Google Gemini API (opt-in)
# 4. OpenRouter Free Models Router
#
# Todos los modelos se publican bajo el alias lógico definido en pi-models.nix.
# Las credenciales proceden de SOPS y solo se exportan al proceso LiteLLM.
{
  config,
  lib,
  pkgs,
  ...
}: let
  models = import ./pi-models.nix;

  secretsText = builtins.readFile config.sops.defaultSopsFile;
  hasSecret = name: lib.hasInfix "${name}:" secretsText;

  hasGroq = hasSecret "groq-api-key";
  hasCloudflare =
    hasSecret "cloudflare-api-key"
    && hasSecret "cloudflare-account-id";
  hasGemini = models.enableGeminiFreeTier && hasSecret "gemini-api-key";
  hasOpenRouter = hasSecret "openrouter-api-key";
  hasDashscope = hasSecret "dashscope-api-key";
  hasDeepSeek = hasSecret "deepseek-api-key";
  hasMasterKey = hasSecret "litellm-master-key";

  hasAnyProvider =
    hasGroq
    || hasCloudflare
    || hasGemini
    || hasOpenRouter
    || hasDashscope
    || hasDeepSeek;
  enableLiteLLM = hasMasterKey && hasAnyProvider;

  # Explicit model groups make provider fallback observable and deterministic.
  # The public alias remains models.alias; backup groups are private routing targets.
  # Providers without configured SOPS credentials are omitted from the chain.
  activeProviders =
    (lib.optionals hasGroq [
      {
        name = "groq";
        litellm_params = {
          model = "groq/qwen/qwen3.8-27b";
          api_key = "os.environ/GROQ_API_KEY";
        };
        model_info = {
          cooldown_time = 300;
          allowed_fails_policy = {
            RateLimitErrorAllowedFails = 0;
            ServiceUnavailableErrorAllowedFails = 1;
          };
        };
      }
    ])
    ++ (lib.optionals hasCloudflare [
      {
        name = "cloudflare";
        litellm_params = {
          model = "openai/@cf/qwen/qwen3.8-27b";
          api_base = "os.environ/CLOUDFLARE_API_BASE";
          api_key = "os.environ/CLOUDFLARE_API_KEY";
        };
        model_info = {
          cooldown_time = 86400;
          allowed_fails_policy = {
            RateLimitErrorAllowedFails = 0;
          };
        };
      }
    ])
    ++ (lib.optionals hasGemini [
      {
        name = "gemini";
        litellm_params = {
          model = "gemini/gemini-3.7-flash";
          api_key = "os.environ/GEMINI_API_KEY";
        };
        model_info = {
          cooldown_time = 300;
          allowed_fails_policy = {
            RateLimitErrorAllowedFails = 0;
            ServiceUnavailableErrorAllowedFails = 1;
          };
        };
      }
    ])
    ++ (lib.optionals hasOpenRouter [
      {
        name = "openrouter";
        litellm_params = {
          model = "openrouter/openrouter/free";
          api_key = "os.environ/OPENROUTER_API_KEY";
        };
        model_info = {
          cooldown_time = 86400;
          allowed_fails_policy = {
            RateLimitErrorAllowedFails = 0;
          };
        };
      }
    ]);

  # The first configured provider owns the public alias. Every subsequent
  # provider has a distinct internal model group used only by LiteLLM fallback.
  fallbackModelNames =
    lib.imap0
    (
      index: provider:
        if index == 0
        then models.alias
        else "${models.alias}-${provider.name}"
    )
    activeProviders;

  deployments =
    lib.imap0
    (index: provider: {
      model_name = builtins.elemAt fallbackModelNames index;
      inherit (provider) litellm_params;
      model_info =
        provider.model_info
        // {
          id = "${models.alias}-${provider.name}";
        };
    })
    activeProviders
    ++ (lib.optionals hasDashscope [
      {
        model_name = "qwen-flash";
        litellm_params = {
          model = "dashscope/qwen-flash";
          api_base = "https://dashscope-intl.aliyuncs.com/compatible-mode/v1";
          api_key = "os.environ/DASHSCOPE_API_KEY";
        };
      }
    ])
    ++ (lib.optionals hasDeepSeek [
      {
        model_name = "deepseek-flash";
        litellm_params = {
          model = "deepseek/deepseek-flash";
          api_key = "os.environ/DEEPSEEK_API_KEY";
        };
      }
    ]);

  # LiteLLM walks this list in order. If a target fails, it continues to
  # the next target; if one succeeds, the chain stops and returns that result.
  fallbackGroups =
    if builtins.length fallbackModelNames > 1
    then [
      {
        "${models.alias}" = builtins.tail fallbackModelNames;
      }
    ]
    else [];

  litellmConfig = pkgs.writeText "pi-litellm-config.json" (builtins.toJSON {
    model_list = deployments;

    general_settings = {
      master_key = "os.environ/LITELLM_MASTER_KEY";
    };

    router_settings = {
      routing_strategy = "simple-shuffle";
      # Fallbacks are explicit model groups, independent of order-based routing.
      fallbacks = fallbackGroups;
      # One attempt per provider; the fallback list advances to the next group.
      num_retries = 0;
      retry_policy = {
        RateLimitErrorRetries = 0;
      };
      max_fallbacks = 4;
      cooldown_time = 300;
    };
  });

  exportSecret = enabled: secretName: envName:
    lib.optionalString enabled ''
      SECRET_PATH="${config.sops.secrets.${secretName}.path}"
      if [[ ! -r "$SECRET_PATH" ]]; then
        echo "LiteLLM: no puedo leer $SECRET_PATH" >&2
        exit 1
      fi

      ${envName}="$(< "$SECRET_PATH")"
      export ${envName}
      if [[ -z "''${${envName}:-}" ]]; then
        echo "LiteLLM: el secreto ${secretName} está vacío." >&2
        exit 1
      fi
    '';

  litellmStart = pkgs.writeShellApplication {
    name = "litellm-start";
    text = ''
      set -euo pipefail

      ${exportSecret enableLiteLLM "litellm-master-key" "LITELLM_MASTER_KEY"}
      if [[ ! "$LITELLM_MASTER_KEY" =~ ^sk-.{32,}$ ]]; then
        echo "LiteLLM: master key inválida." >&2
        exit 1
      fi

      ${exportSecret hasGroq "groq-api-key" "GROQ_API_KEY"}
      ${exportSecret hasCloudflare "cloudflare-api-key" "CLOUDFLARE_API_KEY"}
      ${exportSecret hasCloudflare "cloudflare-account-id" "CLOUDFLARE_ACCOUNT_ID"}

      ${lib.optionalString hasCloudflare ''
        CLOUDFLARE_API_BASE="https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID/ai/v1"
        export CLOUDFLARE_API_BASE
      ''}

      ${exportSecret hasGemini "gemini-api-key" "GEMINI_API_KEY"}
      ${exportSecret hasOpenRouter "openrouter-api-key" "OPENROUTER_API_KEY"}

      ${exportSecret hasDashscope "dashscope-api-key" "DASHSCOPE_API_KEY"}
      ${exportSecret hasDeepSeek "deepseek-api-key" "DEEPSEEK_API_KEY"}
      exec ${pkgs.litellm}/bin/litellm \
        --config ${litellmConfig} \
        --host 127.0.0.1 \
        --port 4000 \
        --num_workers 1
    '';
  };
in {
  home.packages = lib.optionals enableLiteLLM [pkgs.litellm];

  sops.secrets = lib.mkMerge [
    (lib.mkIf enableLiteLLM {
      "litellm-master-key".mode = "0400";
    })
    (lib.mkIf hasGroq {
      "groq-api-key".mode = "0400";
    })
    (lib.mkIf hasCloudflare {
      "cloudflare-api-key".mode = "0400";
      "cloudflare-account-id".mode = "0400";
    })
    (lib.mkIf hasGemini {
      "gemini-api-key".mode = "0400";
    })
    (lib.mkIf hasOpenRouter {
      "openrouter-api-key".mode = "0400";
    })

    (lib.mkIf hasDashscope {
      "dashscope-api-key".mode = "0400";
    })

    (lib.mkIf hasDeepSeek {
      "deepseek-api-key".mode = "0400";
    })
  ];

  systemd.user.services.litellm = lib.mkIf enableLiteLLM {
    Unit = {
      Description = "Pi LiteLLM multi-provider failover gateway";
      After = ["sops-nix.service"];
      Requires = ["sops-nix.service"];
    };

    Service = {
      Type = "simple";
      ExecStart = "${litellmStart}/bin/litellm-start";
      Restart = "on-failure";
      RestartSec = "5s";
      Environment = [
        "HOME=${config.home.homeDirectory}"
        "PYTHONUNBUFFERED=1"
        "DO_NOT_TRACK=true"
        "SCARF_NO_ANALYTICS=true"
      ];
    };

    Install.WantedBy = ["default.target"];
  };
}
