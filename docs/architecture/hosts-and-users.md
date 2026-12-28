# Declarations and implementation

Declarations are data (`hosts/`, `users/`); implementation is `modules/` and
`flake/`. `flake.nix` sets `declarations = ./.`; another repository can call
`lib.mkOutputs ./.` instead.

| What changes                       | Where it goes                              |
| ---------------------------------- | ------------------------------------------ |
| Host roles, profiles, features     | `hosts/<host>/host.toml`                   |
| Hardware and disks                 | `hosts/<host>/` (`*.nix`, `disko/`)        |
| Account, secrets list, identity    | `users/<user>/user.toml`                   |
| Extra preferences of one user      | `users/<user>/home.nix` (optional)         |
| One user on one host               | `hosts/<host>/users/<user>.nix` (optional) |
| Shared public identity descriptors | `users/_shared/`                           |
| Optional capability                | `modules/features/<name>/`                 |
| Bundle of features or form factor  | `modules/roles/<name>/`                    |

## Secrets per user

`hosts/<host>/secrets.yaml` is shared. A user with their own editing key uses
`hosts/<host>/users/<user>.secrets.yaml` instead, with a matching rule in
`.sops.yaml`. It must hold every secret listed in that `user.toml`.

## Waydroid

The APK is not versioned. Copy it to `/var/lib/waydroid-apks/xuper.apk`;
without it, the initialization service is skipped.
