# Declarations and implementation

Declarations are data (`hosts/`, `users/`, `.sops.yaml`). Implementation is
`modules/` and `flake/`. Adding a host or a user never requires editing a module.

| What changes                        | Where it goes                              |
| ----------------------------------- | ------------------------------------------ |
| Roles, profiles, features, settings | `hosts/<host>/host.toml`                   |
| Keyboard remap device IDs           | `[keyboard.remap]` in `host.toml`          |
| Hardware and disks                  | `hosts/<host>/` (`*.nix`, `disko/`)        |
| Account, secrets, identity          | `users/<user>/user.toml`                   |
| Extra preferences of one user       | `users/<user>/home.nix` (optional)         |
| One user on one host                | `hosts/<host>/users/<user>.nix` (optional) |
| Optional capability                 | `modules/features/<name>/`                 |
| Bundle of features or form factor   | `modules/roles/<name>/`                    |
| Work profile                        | `modules/profiles/<name>/`                 |

## Rules

- `roles` needs at least one entry and at most one form factor.
- `profiles.build` lists what is built; `profiles.default` is the base system.
- `[settings.<feature>]` is rejected when the feature is disabled.
- `[featureSecrets]` in `user.toml` applies only where the feature is enabled.

## Separate declarations repository

Run `nix flake init -t github:workwithdevia/desktop-nix-config#declarations`,
then copy `hosts/`, `users/` and `.sops.yaml`. The flake calls
`core.lib.mkOutputs ./.`. To reinstall from it, set `REPO_URL` for `install`.

## Secrets per user

`hosts/<host>/secrets.yaml` is shared. A user with their own editing key uses
`hosts/<host>/users/<user>.secrets.yaml` instead, with a matching rule in
`.sops.yaml`. It must hold every secret that `user.toml` declares for that host.

## Waydroid

The APK is not versioned. Copy it to `/var/lib/waydroid-apks/xuper.apk`;
without it, the initialization service is skipped.
