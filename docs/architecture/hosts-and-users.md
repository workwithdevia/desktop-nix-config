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

Known limit: `hosts/<host>/secrets.yaml` is encrypted for one editing key.
A second person with their own key needs their own secrets file.
