# pi-issue wrapper.
{
  pkgs,
  models,
  litellmKeyPath,
  piModelsConfig,
}: let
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

      export PI_PROMPT_DIR="${../../../../../scripts/pi-prompts}"
      export PI_MODEL_PLAN="''${PI_MODEL_PLAN:-${models.planner}}"
      export PI_MODEL_IMPLEMENT="''${PI_MODEL_IMPLEMENT:-${models.implementer}}"
      export PI_MODEL_REVIEW="''${PI_MODEL_REVIEW:-${models.reviewer}}"

      ${builtins.readFile ../../../../../scripts/pi-issue}
    '';
  };
in
  piIssue
