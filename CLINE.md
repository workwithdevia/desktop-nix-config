# Agent instructions

Before proposing or making changes, read [PROJECT_CONTEXT.md](./PROJECT_CONTEXT.md) and verify its claims against the active imports. It summarizes the architecture, hosts, boot profiles, package boundaries, and validation commands.
Consult [ROADMAP.md](./ROADMAP.md) for candidate future work; roadmap entries are proposals, not authorization to implement them.

Working rules:

- Check `git status` before editing and preserve existing local changes.
- Keep NixOS (system and services), Home Manager (user configuration and packages), host profiles, and work modes separate.
- Do not activate inactive modules or move packages between Common, Development, Design, SecurityAudit, desktop, or laptop scopes without an explicit need.
- When changing a mode's packages, update the profile map and `role-boundaries` assertions.
- Do not modify hardware, partitioning, secrets, or flake dependencies for an unrelated task.
- Do not run deployments, `make clean`, generation collection, `nixos-rebuild switch`, or destructive commands without explicit authorization.
- Validate Nix changes with Alejandra, Statix, and the smallest check covering the behavior changed.

SecurityAudit is for defensive, authorized analysis. The presence of security tools does not authorize testing third-party systems.
