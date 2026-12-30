# agrolab

Creates AgroLab working directories owned by the primary user.

Disabled unless `host.toml` or one of its roles enables it. Typed settings are
declared in [default.nix](./default.nix); see [example.toml](./example.toml).

## Manual steps

Set the flag, `git add` the host file and deploy the host yourself. Back up the data: persistence does not manage these directories.

## Secrets

None.

## Security risks

The directories are not a backup. On a host with an ephemeral root they would be lost.
