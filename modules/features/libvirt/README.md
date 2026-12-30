# libvirt

libvirt, with passwordless start and stop for the primary user.

Disabled unless `host.toml` or one of its roles enables it. Typed settings are
declared in [default.nix](./default.nix); see [example.toml](./example.toml).

## Manual steps

Set the flag, `git add` the host file and deploy the host yourself.

## Secrets

None.

## Security risks

Managing system virtual machines is close to root access.
