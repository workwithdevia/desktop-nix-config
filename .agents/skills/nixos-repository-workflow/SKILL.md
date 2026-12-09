---
name: nixos-repository-workflow
description: Use when starting work in desktop-nix-config, identifying flake hosts or specialisations, tracing module ownership, or planning a repository change.
---

# NixOS repository workflow

1. Confirm root: `git rev-parse --show-toplevel`; inspect branch, staged and unstaged changes.
2. Read `AGENTS.md`, `docs/ai/PROJECT_CONTEXT.md`, `README.md`, `flake.nix`, and relevant host/module entry points.
3. Discover current outputs instead of relying on memory:
   - `nix eval --json --no-write-lock-file .#nixosConfigurations --apply builtins.attrNames`
   - inspect host imports and the `specialisation` option in the relevant configuration.
4. Trace the owning option/module and all imports before editing. Search for existing options and definitions to avoid duplicates.
5. Identify whether a change is system-wide, host-specific, specialisation-specific, or Home Manager-specific.
6. Propose a minimal plan. Preserve dirty work and keep the patch within the requested scope.
7. Validate targeted files and affected hosts. State whether validation was parse, evaluation, build, or activation.

Never assume an old path, host name, profile name, package version, or module layout still exists. Recheck the checkout.
