# Local multi-host operations

This repository manages physical NixOS computers. It does not manage cloud resources, virtualization hosts or external on-premise infrastructure. The declarative source is the flake, and its hosts are generated from `hosts/<host>/host.toml`.

## Quick validation

```bash
nix fmt -- --check
statix check
deadnix --fail .
gitleaks dir --redact --no-banner .
nix flake check --no-build
```

## Building all hosts

Each host is exposed as `checks.x86_64-linux.host-<name>` from `config.system.build.toplevel`. To build all checks (hosts included):

```bash
nix flake check --max-jobs 1 --cores 2
```

Or run `scripts/validate-local-hosts.sh --build`.

## Adding a computer

1. Create `hosts/<name>/host.toml` with `system`, `roles`, `users`, AGE recipient and `features`.
2. Reuse `modules/roles/`, a composition from `modules/desktop/` and the users.
3. Declare new options with `mkEnableOption`, without enabling optional capabilities on existing hosts.
4. Run `nix flake show`, `nix flake check --no-build` and `nix flake check --max-jobs 1 --cores 2`.
5. Make sure the `host-<name>` check shows up.

Do not run `sudo`, `nixos-rebuild switch` or `home-manager switch` during validation or agent work.
