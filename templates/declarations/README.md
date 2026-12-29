# Personal declarations repository

This repository contains machine and user declarations. The reusable NixOS and Home Manager implementation remains in `desktop-nix-config`.

The template `flake.nix` delegates to `core.lib.mkOutputs ./.`; the core flake therefore evaluates the `hosts/` and `users/` trees from this repository while retaining the implementation and dependency graph from the core project.

## Bootstrap

1. Create the repository from the template:

   ```bash
   nix flake init -t github:workwithdevia/desktop-nix-config#declarations
   ```

2. Copy `hosts/`, `users/`, and `.sops.yaml` from an audited working tree. Preserve the relative paths referenced by `host.toml` and `user.toml`, including host-local Nix modules and encrypted SOPS files that are still required.
3. Review every copied file before committing it. Do not copy `users/_shared/nix.age-plugin-sshagent.identity`: it is currently tracked in the public core repository and must be treated as exposed credential material. More generally, the current user schema requires `sops.identity` to exist below `users/`, but flake source contents are copied into the Nix store. Do not satisfy that requirement by placing a private identity or plaintext secret in the declarations flake. The declarations split is not ready for operational use until the identity contract is redesigned to refer to securely provisioned material outside the flake source and the consuming modules are adapted. This script does not create, rotate, decrypt, or replace credentials.
4. Pin the core implementation in this repository's lock file and commit it:

   ```bash
   nix flake lock
   git add flake.nix flake.lock hosts users .sops.yaml
   ```

5. Validate the external declarations repository:

   ```bash
   nix flake check
   ```

6. Create additional hosts with the command exposed by the core flake:

   ```bash
   nix run .#new-host -- --help
   ```

## Secrets and identity

- This template creates, decrypts, rotates, or re-encrypts no secrets.
- Keep SOPS YAML files encrypted. Preserve the existing recipient configuration only after reviewing that it belongs in this repository.
- No new secret is needed merely to split declarations. When adding a host or user later, create or update only the necessary public AGE recipient metadata and SOPS-encrypted ciphertext through a separately reviewed process.
- Never commit private SSH keys, private AGE identities, recovery codes, API tokens, or plaintext secret files. The current `user.toml` schema requires an identity file path below `users/`, which puts that file inside the flake source and therefore the Nix store. The present public core repository also contains a credential-bearing SSH-agent AGE identity at that boundary. Do not copy it. The identity-path contract must be redesigned to consume externally provisioned material before this declarations repository can be used safely and pass the current schema.

## Boundaries and risks

- Keep reusable feature implementations, roles, compositions, and schemas in the core repository. Keep machine inventory, per-user metadata, host-specific hardware facts, and personal overrides in this declarations repository.
- Keep the declarations repository private: TOML can contain usernames, UIDs, SSH public keys, network addresses, display layouts, and personal settings even when it contains no plaintext password.
- The core input is pinned by `flake.lock`. Updating the core revision is a compatibility change: run the full checks after each deliberate update because the TOML schemas and module catalogue can evolve.
- The `external-declarations` check verifies that the separated declaration root produces the same validated host metadata. It does not make private data safe to publish and does not replace secret hygiene.
- Do not create a NixOS feature toggle for this split. It is a flake-composition boundary, not a host runtime capability.

## Expected result

The core repository can remain reusable while this repository owns personal host and user declarations. The existing hosts continue to be built from their declarations; moving the declarations does not require duplicating the NixOS or Home Manager implementation.
