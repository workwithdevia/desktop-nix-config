---
name: nixos-validation
description: Use when validating Nix expressions, formatting, module imports, flake outputs, or system configuration changes before activation.
---

# NixOS validation workflow

1. Start with syntax/format checks on touched files. Use the repository's configured formatter; do not reformat unrelated files.
2. When available, run `alejandra --check`, `statix check`, and `deadnix --fail` on relevant files. Report missing tools rather than claiming success.
3. Parse Nix files with `nix-instantiate --parse FILE` when applicable.
4. Evaluate specific outputs using `nix eval --no-write-lock-file --extra-experimental-features 'nix-command flakes' ...`.
5. For a host, discover valid flake attributes and evaluate the relevant option or `config.system.build.toplevel.drvPath`. Evaluate every host affected by shared modules when feasible.
6. Keep evaluation and build separate from activation. Never run `nixos-rebuild switch`, reboot, or restart services unless explicitly requested.
7. Do not update `flake.lock`; preserve it byte-for-byte unless dependency changes were requested.
8. Report exact commands and outcomes, including warnings, skipped checks, and any unverified host.
