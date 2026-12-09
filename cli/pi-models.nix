# Fuente única de modelos para Pi, LazyGit y pi-issue.
# Los agentes usan el mismo alias lógico; LiteLLM rota los proveedores.
{
  provider = "litellm";
  gateway = "http://127.0.0.1:4000";
  alias = "pi-free";

  # Google Free tier: requiere aceptar sus condiciones de privacidad.
  enableGeminiFreeTier = true;

  planner = "pi-free";
  implementer = "pi-free";
  reviewer = "pi-free";
  commit = "pi-free";
  interactive = "pi-free";
}
