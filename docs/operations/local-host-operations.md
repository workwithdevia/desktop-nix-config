# Local multi-host operations

This repository implements physical NixOS computers. The host flake root is
`~/desktop-nix-host`; host declarations are in `hosts/<host>/host.toml`.

## Quick validation

```bash
nix fmt -- --check
statix check
deadnix --fail .
gitleaks dir --redact --no-banner .
gitleaks dir --redact --no-banner ~/desktop-nix-host
cd ~/desktop-nix-host
nix flake check --no-build
```

## Building all hosts

Each host is exposed as `checks.x86_64-linux.host-<name>` from
`config.system.build.toplevel`. Run from `~/desktop-nix-host` to build all
checks (hosts included):

```bash
nix flake check --max-jobs 1 --cores 2
```

Or run `scripts/validate-local-hosts.sh --build`.

Local Makefile builds and checks intentionally use the working trees. For
deployment, use the GitHub host flake so host declarations are fetched remotely:

```bash
sudo nixos-rebuild dry-activate --flake github:workwithdevia/desktop-nix-host#laptop
sudo nixos-rebuild switch --flake github:workwithdevia/desktop-nix-host#laptop
```

The host repository's lock file pins the implementation revision. Host
declaration updates are picked up from GitHub; implementation updates require
an intentional lock update in the host repository. The host flake and its
declarations must be pushed before the remote commands can use local changes.

## Adding a computer

1. From `~/desktop-nix-host`, run
   `nix run .#new-host -- <name> --role <role> --compositor sway --shell gpui --user <user> --host-age-recipient "$HOST_AGE_RECIPIENT" --implementation-root ../desktop-nix-config`
   to preview a declaration and module; add `--apply` to write them.
   Set `HOST_AGE_RECIPIENT` to the output of
   `ssh-to-age -i /path/to/ssh_host_ed25519_key.pub` first.
2. Reuse `modules/roles/`, a composition from `modules/desktop/` and the users.
3. Declare new options with `mkEnableOption`, without enabling optional capabilities on existing hosts.
4. Run `nix flake show`, `nix flake check --no-build` and `nix flake check --max-jobs 1 --cores 2`.
5. Make sure the `host-<name>` check shows up.

Do not run `sudo`, `nixos-rebuild switch` or `home-manager switch` during validation or agent work.
