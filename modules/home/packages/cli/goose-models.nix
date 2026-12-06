# Fuente única de modelos Goose para agent.nix, Lazygit y goose-issue.
# OpenRouter puede cambiar aliases, proveedores y tarifas: revisa antes de fijarlos.
{
  provider = "openrouter";
  planner = "deepseek/deepseek-v4-pro-0813";
  implementer = "deepseek/deepseek-v4.1-flash-1017";
  reviewer = "openrouter/free";
  commit = "openrouter/free";
  interactive = "deepseek/deepseek-v4.1-flash-1017";
}
