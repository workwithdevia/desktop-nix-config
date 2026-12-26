# Single source of models for Pi, LazyGit and pi-issue.
# Agents use the same logical alias; LiteLLM rotates the providers.
{
  provider = "litellm";
  gateway = "http://127.0.0.1:4000";
  alias = "pi-free";

  # Google Free tier: requires accepting its privacy terms.
  enableGeminiFreeTier = true;

  planner = "pi-free";
  implementer = "pi-free";
  reviewer = "pi-free";
  commit = "pi-free";
  interactive = "pi-free";
}
