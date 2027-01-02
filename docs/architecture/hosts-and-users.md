# Declarations and implementation

Declarations are data (`hosts/`, `users/`, `identities/`, `.sops.yaml`).
Implementation is `modules/` and `flake/`. Host-specific Nix implementation lives in
`modules/hosts/<host>/`; user Home Manager modules live in
`modules/users/<user>/`. Adding a host or user does not require changing shared
modules, though a new host needs its own implementation modules.

| What changes                            | Where it goes                                          |
| --------------------------------------- | ------------------------------------------------------ |
| Roles, work profiles, features/settings | `hosts/<host>/host.toml`                               |
| Host-specific identity and plugins      | `[userSettings.<user>]` in `host.toml`                 |
| Desktop effects/performance profile     | `[desktop].visualProfile` in `host.toml`               |
| Keyboard remap device IDs               | `[keyboard.remap]` in `host.toml`                      |
| Hardware and disks                      | `modules/hosts/<host>/` (`*.nix`, `disko/`)            |
| Account, secret names, theme/light mode | `users/<user>/user.toml`                               |
| Public administration identity          | `identities/administration/`                           |
| Extra user-specific implementation      | `modules/users/<user>/home.nix` (optional)             |
| Exceptional host-user implementation    | `modules/hosts/<host>/users/<user>.nix` (optional)     |
| Optional capability                     | `modules/features/<name>/`                             |
| Feature docs and examples               | `README.md`, `example.toml` next to the feature module |
| Bundle of features or form factor       | `modules/roles/<name>/`                                |
| Work-mode package set                   | `modules/profiles/<name>/`                             |

## Rules

- `roles` needs at least one entry and at most one form factor.
- `profiles.build` lists what is built; `profiles.default` is the base system.
  Profiles select work-related application packages, not host services,
  hardware or desktop plugins.
- `[settings.<feature>]` is rejected when the feature is disabled.
- `[featureSecrets]` in `user.toml` applies only where the feature is enabled.
- Every listed host user has a `[userSettings.<user>]` table. It owns the
  host-specific SOPS provider and Dux plugin allowlist; account details and
  user-wide Dux theme preferences stay in `user.toml`.
- A physical SOPS identity is the user's own
  `/home/<user>/.ssh/sops_ed25519`; Nix never reads the key. The
  `identities/administration/` descriptor is a separate administration
  Bitwarden identity and is never substituted for a user's physical key.
- The desktop and laptop currently use physical Home Manager SOPS identities.
  Every host's `system-secrets.yaml` is encrypted for both its host recipient
  and the administration Bitwarden recipient, so an administrator can recover
  installation data through the Bitwarden socket. Each provisioned physical
  SOPS key is stored as a nested AGE recovery envelope in its system secrets.
  A user's physical identity
  decrypts only that host's Home Manager `secrets.yaml`. Physical-mode Home
  Manager does not install `age-plugin-sshagent`, link the administration
  descriptor or expose a Bitwarden SOPS alias. The explicit host-bootstrap
  tools use Bitwarden only to decrypt `system-secrets.yaml` and the one-time
  bootstrap. The desktop Bitwarden Dux plugin and agent socket remain separate
  from the user's SOPS identity.
- The Bitwarden Dux plugin, `sops.enableBitwardenAgent`, plugin settings and bar
  widget are enabled together. If the user does not select it, the plugin and
  Bitwarden CLI dependencies are not installed for that host.

## Separate declarations repository

When the separate declarations repository is ready, initialize it with
`nix flake init -t github:workwithdevia/desktop-nix-config#declarations`.
The flake calls `core.lib.mkOutputs ./.`; the
[template README](../../templates/declarations/README.md) covers bootstrap,
identity handling and risks. Declarations contain data only; all Nix modules,
including host- and user-specific code, stay in this repository. To install
from the declarations repository, set `REPO_URL` for `install`.

| Boundary    | Rule                                                                           |
| ----------- | ------------------------------------------------------------------------------ |
| Paths       | Descriptor paths are relative to `identities/`; runtime SSH paths are absolute |
| Inputs      | The personal flake has one input, `core`; core inputs stay locked              |
| Purity      | Runtime identity files are never read during evaluation                        |
| Nix code    | Features, roles, profiles and host modules stay in the core repository         |
| Persistence | The core persists `~/repos` and `~/desktop-nix-config`                         |

## Secrets per user

`hosts/<host>/secrets.yaml` is shared. A user with their own editing key uses
`hosts/<host>/users/<user>.secrets.yaml` instead, with a matching rule in
`.sops.yaml`. It must hold every secret that `user.toml` declares for that host.

## Waydroid

The APK is not versioned. Copy it to `/var/lib/waydroid-apks/xuper.apk`;
without it, the initialization service is skipped.
