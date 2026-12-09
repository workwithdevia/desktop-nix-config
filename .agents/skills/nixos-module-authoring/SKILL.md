---
name: nixos-module-authoring
description: Use when creating or modifying NixOS/Home Manager modules, options, profiles, host imports, services, packages, or systemd configuration.
---

# NixOS module authoring

- Follow the repository's existing module structure, naming, formatting, option types, and import conventions. Inspect neighboring modules first.
- Prefer declarative options and typed module interfaces (`lib.mkOption`, `lib.mkEnableOption`, `lib.mkIf`, `lib.mkDefault`, `lib.mkForce` only when justified).
- Put reusable behavior in shared modules and host-specific behavior in host modules. Respect specialisations and feature flags; do not accidentally enable a feature on every host.
- Avoid imperative activation scripts when a native NixOS/Home Manager option or systemd/tmpfiles declaration exists.
- Keep secrets out of Nix strings, derivations, logs, generated scripts, and Git. Use the repository's existing SOPS/age pattern.
- Do not add a flake input or update `flake.lock` for a small package/module change unless required and approved.
- Make dependencies explicit. Do not assume a binary is globally installed on NixOS; use `pkgs`, `runtimeInputs`, or a project dev shell.
- Before implementation, search for existing definitions and check option ownership to avoid duplicate/conflicting declarations.
- After implementation, format only touched Nix files and evaluate each affected host.
