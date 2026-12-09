---
name: safe-shell-scripts
description: Use when writing diagnostic, installation, migration, patch, backup, rollback, or maintenance scripts for this NixOS repository.
---

# Safe shell script standards

- Deliver complete self-contained scripts, not partial fragments, when the user asks for an executable script.
- Use `set -Eeuo pipefail` and safe quoting; validate arguments and repository paths.
- Dry-run by default; require an explicit `--apply` for writes. Make repeated runs idempotent.
- Inspect Git state first; never reset, stash, stage, commit, push, or change remotes without explicit permission.
- Never overwrite an existing user file silently. Preserve prior contents, create a backup, and provide guarded rollback that refuses to overwrite files changed since application.
- Avoid destructive cleanup and broad `sudo` operations. Explain any privileged command before use.
- Do not assume utilities are installed globally on NixOS. Use `nix shell nixpkgs#... -c ...` for temporary tooling where practical; do not install system-wide runtimes without approval.
- Do not mutate `/nix/store` or Home Manager symlink targets. Resolve symlinks and find the declarative owner.
- Validate scripts with `bash -n`; use ShellCheck if available. Test apply/rollback on a temporary fixture before presenting a risky script.
- Log changes and clearly distinguish dry-run, file writes, evaluation, build, and activation.
