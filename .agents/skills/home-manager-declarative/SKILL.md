---
name: home-manager-declarative
description: Use when changing user packages, dotfiles, shell configuration, Pi/Gentle Shell, MCP, agent instructions, or any Home Manager-managed file.
---

# Home Manager ownership and mutable application state

- Home Manager declarations are the source of truth for managed dotfiles and user configuration.
- Inspect `readlink`, `readlink -f`, `stat`, and the owning Home Manager declaration before touching an existing path.
- Never write through, unlink, replace, chmod, or chown a Home Manager symlink or anything under `/nix/store`.
- Put declarative configuration in the appropriate Home Manager module and import it through the existing user/host structure.
- Separate immutable/declarative config from mutable application state. Do not redirect an entire application profile unless its effects on settings, credentials, history, packages, and sessions are understood.
- For Pi, project instructions belong in the repository's `AGENTS.md`; portable project skills can live in `.agents/skills/<skill-name>/SKILL.md` (the project must be trusted for Pi to load project skills). Pi also supports `.pi/skills/`.
- Do not run Gentle AI `sync` against Home Manager-managed `~/.pi/agent/mcp.json` or `APPEND_SYSTEM.md` symlinks. If integration requires writes, use a documented workspace-scoped or isolated state path and verify the tool's actual path resolution first.
- Do not install Node.js globally just because a package has a Node-based installer. Use the existing package runtime or a narrowly scoped Nix environment only when needed and approved.
- After changing Pi instructions or skills, start a new Pi session or use `/reload` as appropriate; confirm the repo is trusted so project resources load.
