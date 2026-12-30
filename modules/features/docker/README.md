# docker

Docker engine, with passwordless start and stop for the primary user.

Disabled unless `host.toml` or one of its roles enables it. Typed settings are
declared in [default.nix](./default.nix); see [example.toml](./example.toml).

## Manual steps

Set the flag, `git add` the host file and deploy the host yourself.

## Secrets

None.

## Security risks

Access to the Docker socket is equivalent to root. `docker0` is a trusted firewall interface, and Podman stops providing the `docker` command.
