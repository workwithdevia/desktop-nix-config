<!-- BEGIN desktop-nix-config managed AI context -->

# desktop-nix-config: AI project context

This document records user-confirmed operational context. It is not a substitute for inspecting the current checkout or live machine. Facts may become stale; verify before acting.

## Repository and deployment

- Repository: `operator/desktop-nix-config` (public GitHub repository).
- Common local path: `~/desktop-nix-config`.
- The user has previously used `make switch`, which invokes `sudo nixos-rebuild switch --flake .#desktop`. Inspect the current `Makefile` before relying on this command.
- Known flake host names have included `desktop` and `laptop`; known specialisations have included `Common`, `Development`, `Design`, and `SecurityAudit`. Enumerate current `nixosConfigurations` and inspect the host definitions before selecting one.
- A previously used shared module entry point was `modules/nixos/core/default.nix`; never assume it is unchanged. Inspect current imports and module layout.

## Declarative ownership

- The user expects persistent configuration to be implemented declaratively in NixOS/Home Manager.
- Home Manager-managed files can be symlinks into `/nix/store`. Treat the store as immutable and do not replace these links with regular files.
- The user has Pi installed and has installed `gentle-pi` inside Pi. Gentle AI's nested executable has previously existed under `~/.pi/agent/npm/node_modules/gentle-pi/.gentle-ai/`; it is not necessarily on `PATH`.
- The user does not want Node.js installed globally just to use Pi/Gentle Shell. Do not add a global Node package without explicit approval.
- A previous `gentle-ai sync` failed because it refused to read Home Manager symlinks at `~/.pi/agent/mcp.json` and `~/.pi/agent/APPEND_SYSTEM.md`. Do not rerun that sync against the same managed paths or alter those symlinks. Investigate supported isolated project/workspace scope first.

## Desktop and development environment

- The desktop stack has included SwayFX on Wayland and DankMaterialShell (DMS). Check current service names and active configuration rather than assuming.
- The user uses WezTerm and Zellij and prefers preserving their current workflows when proposing alternatives.
- The user prefers complete, directly runnable, idempotent scripts with dry-run, validation, backup, and rollback rather than partial snippets.
- The user's hardware is resource-constrained relative to large builds (approximately 16 GiB RAM in a prior report). Prefer lightweight dependencies and bounded concurrency.

## Storage and persistence facts

- `/home/operator` has previously been mounted as tmpfs; verify with `findmnt` before relying on that state.
- `/persist` has previously been a separate ext4-backed persistent mount.
- `/agrolab` is on the root NVMe ext4 filesystem, NOT under `/persist`. Do not assume its contents disappear on reboot or are ephemeral.
- Project workspaces and bind mounts may change; use `findmnt -T PATH` and inspect persistence modules before moving or deleting data.

## Secrets and credentials

- SOPS-encrypted host declarations and secrets are kept in the sibling
  `~/desktop-nix-host` repository, which is the host flake root and imports the
  implementation through its pinned input. Verify the current checkout.
- Never reveal decrypted values, private keys, tokens, API keys, or credential contents. Prefer checking file names, metadata, and Nix references.

## Current task defaults

- Start in read-only inspection mode.
- Preserve unrelated Git changes and `flake.lock`.
- Prefer an explicit, minimal diff; no commit, push, or system activation unless requested.
- Respond in Spanish unless the user switches language.

<!-- END desktop-nix-config managed AI context -->
