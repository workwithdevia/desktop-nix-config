{lib, ...}: {
  sops.secrets = lib.genAttrs [
    "cloudflare-account-id"
    "cloudflare-api-key"
    "dashscope-api-key"
    "deepseek-api-key"
    "gemini-api-key"
    "gitlab/mcp_token"
    "groq-api-key"
    "litellm-master-key"
    "openrouter-api-key"
  ] (_: {mode = "0400";});
}
