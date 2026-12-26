# Hosts and users

| What changes                                          | Where it goes                              |
| ----------------------------------------------------- | ------------------------------------------ |
| One machine (hardware, disks, kernel)                 | `hosts/<host>/`                            |
| Which users, role, desktop and features a machine has | `hosts/<host>/meta.nix`                    |
| One person, on every machine                          | `users/<user>/`                            |
| One person on one machine                             | `hosts/<host>/users/<user>.nix` (optional) |
| Pieces shared by several users                        | `modules/users/`                           |
| Optional system capability                            | `modules/features/<name>/`                 |
| Form factor (desktop, laptop)                         | `modules/roles/<role>/`                    |

A user needs `account.nix` and `home.nix`, and must set `my.sopsIdentity`
(importing `modules/users/admin-home.nix` does it for the current admins).

## Secrets per user

`hosts/<host>/secrets.yaml` is shared. A user with their own editing key uses
`hosts/<host>/users/<user>.secrets.yaml` instead: add a matching rule to
`.sops.yaml`, create the file with `sops` and `git add` it. It replaces the
shared file, so it must hold every secret that user declares.

## Network

`network.trustedSubnets` and `network.droidcamAddress` live in each `meta.nix`.

## Waydroid

The APK is not versioned. Copy it to `/var/lib/waydroid-apks/xuper.apk`;
without it, the initialization service is skipped.
