## Pi Coding Agent + LiteLLM + GitLab (migration)

- Interactive coding agent: Pi Coding Agent (`pkgs.pi-coding-agent`), managed by
  Home Manager's `programs.pi-coding-agent` module.
- Provider: local LiteLLM endpoint `http://127.0.0.1:4000/v1`, bound only to
  `127.0.0.1:4000`. The model alias is `pi-free` and is defined once in
  `modules/home/packages/cli/pi-models.nix`.
- LiteLLM provider order remains Groq -> Cloudflare Workers AI -> Gemini ->
  OpenRouter Free Router, using `litellm_params.order` values 1 to 4. Gemini is
  controlled by `enableGeminiFreeTier`. Credentials are read from SOPS at
  service start and exported only to the LiteLLM process.
- Interactive Pi has the GitLab MCP server configured in
  `~/.pi/agent/mcp.json`. The wrapper reads `gitlab/mcp_token` from SOPS and
  sets `GITLAB_READ_ONLY_MODE=true`. This is an MCP application-level policy,
  not a separate operating-system security boundary.
- LazyGit F5 uses a one-shot Pi call with no tools, no MCP, no extensions, and
  no session. It reads only the staged diff, validates a Conventional Commit
  JSON response, writes `LAZYGIT_PENDING_COMMIT`, and copies the pending text
  to the Wayland clipboard when available. It does not commit automatically.
- `pi-issue` replaces the Goose runner. It preserves `agent::todo` opt-in,
  per-issue worktrees, plan approval, sandboxed implementation, an independent
  no-tools reviewer, a reviewed-diff hash, sensitive-path checks, Conventional
  Commit validation, a second publication approval, push, and Draft MR
  creation. GitLab writes remain in the host `glab` wrapper; Pi receives no
  GitLab CLI credentials or MCP server.
- Issue agents run in Bubblewrap with a read-only host root, hidden HOME and
  secret/runtime paths, a writable assigned worktree and its administrative
  Git directory, and a writable `agent-results` directory. The sandbox shares
  the host network to reach local LiteLLM, so it is not a VM or network-egress
  filter. The sandbox PATH excludes GitLab, SSH, privilege escalation,
  clipboard and system-management commands. Its Nix wrapper permits only
  formatting, evaluation, and `nix flake check --no-update-lock-file`.
- Use a dedicated, low-budget LiteLLM virtual key for issue agents where
  available. The current wrapper reads the configured master key, and a Pi
  Bash tool can inspect its own process environment. Review logs and CI
  independently; `validation.txt` is agent-reported, not an attestation.
- Persistent paths added for Pi: `.pi`, `.cache/pi`, and
  `.local/share/pi-issue-agent`. Keep the previous Goose data directory until
  its contents are intentionally archived or removed.
- The migration does not add a flake input or update `flake.lock`. Do not run
  `nixos-rebuild`, deployment, garbage collection, or disk operations as part
  of validation. Evaluate and build the two host configurations before a
  separate human decision to activate.
