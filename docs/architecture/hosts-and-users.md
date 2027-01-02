# Declarations and implementation

Host and user declarations live in the separate `~/desktop-nix-host` repository
(`hosts/`, `users/`, and `identities/`), alongside host-specific Disko layouts
under `hosts/<host>/disko/`. That repository is the host flake root and calls
the implementation's existing `lib.mkOutputs` interface with its own checkout.
`.sops.yaml` remains in the implementation repository.
Implementation is `modules/` and `flake/`. Hardware and exceptional
host-specific Nix implementation lives in `modules/hosts/<host>/`; Disko
layouts are host declarations under `hosts/<host>/disko/`. User Home Manager modules live in
`modules/users/<user>/`. Adding a host or user does not require changing shared
modules, though a new host needs its own implementation modules.

| What changes                            | Where it goes                                                                        |
| --------------------------------------- | ------------------------------------------------------------------------------------ |
| Roles, work profiles, features/settings | `hosts/<host>/host.toml`                                                             |
| Host-specific identity and plugins      | `[userSettings.<user>]` in `host.toml`                                               |
| Desktop effects/performance profile     | `[desktop].visualProfile` in `host.toml`                                             |
| Keyboard remap device IDs               | `[keyboard.remap]` in `host.toml`                                                    |
| Hardware configuration and overrides    | `modules/hosts/<host>/` (`hardware-configuration.nix`, optional `configuration.nix`) |
| Disk layout                             | `hosts/<host>/disko/*.nix` in the declarations repository                            |
| Account, secret names, theme/light mode | `users/<user>/user.toml`                                                             |
| Public administration identity          | `identities/administration/`                                                         |
| Extra user-specific implementation      | `modules/users/<user>/home.nix` (optional)                                           |
| Exceptional host-user implementation    | `modules/hosts/<host>/users/<user>.nix` (optional)                                   |
| Optional capability                     | `modules/features/<name>/`                                                           |
| Feature docs and examples               | `README.md`, `example.toml` next to the feature module                               |
| Bundle of features or form factor       | `modules/roles/<name>/`                                                              |
| Work-mode package set                   | `modules/profiles/<name>/`                                                           |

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

The separate declarations repository is checked out at `~/desktop-nix-host`.
Evaluate hosts from that repository; its root flake imports the pinned
implementation from the `desktop-nix-config` input. Declaration changes do not
change the implementation repository's lock. Host and user TOML files remain
in the declarations repository. Disko layouts are the only host-specific Nix
modules stored there; shared modules and exceptional host/user implementation
stay in the implementation repository. The
[declarations template README](../../templates/declarations/README.md) covers
portable bootstrap, identity handling and risks.

| Boundary    | Rule                                                                              |
| ----------- | --------------------------------------------------------------------------------- |
| Paths       | Descriptor paths are relative to `identities/`; runtime SSH paths are absolute    |
| Inputs      | The host flake pins `desktop-nix-config`; implementation inputs stay locked       |
| Purity      | Runtime identity files are never read during evaluation                           |
| Nix code    | Shared modules stay in the core; host Disko layouts live in `hosts/<host>/disko/` |
| Persistence | The core persists `~/desktop-nix-host`, `~/repos` and `~/desktop-nix-config`      |

## Secrets per user

`hosts/<host>/secrets.yaml` is shared. A user with their own
editing key uses
`hosts/<host>/users/<user>.secrets.yaml` instead, with a matching rule in
`.sops.yaml`. It must hold every secret that `user.toml` declares for that host.

## Waydroid

The APK is not versioned. Copy it to `/var/lib/waydroid-apks/xuper.apk`;
without it, the initialization service is skipped.
