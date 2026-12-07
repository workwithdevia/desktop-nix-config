# Fuente única de modelos para Goose, LazyGit y goose-issue.
{
  provider = "litellm";
  gateway = "http://127.0.0.1:4000";

  # Google Free tier: requiere aceptación de sus condiciones de privacidad.
  enableGeminiFreeTier = true;

  planner = "goose-free";
  implementer = "goose-free";
  reviewer = "goose-free";
  commit = "goose-free";
  interactive = "goose-free";
}
