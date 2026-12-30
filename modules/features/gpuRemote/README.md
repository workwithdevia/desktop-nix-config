# gpuRemote

Read-only remote GPU queries in the SecurityAudit work profile.

Disabled unless `host.toml` or one of its roles enables it. Typed settings are
declared in [default.nix](./default.nix); see [example.toml](./example.toml).

## Manual steps

Include `SecurityAudit` in `profiles.build`, list the keys under `[featureSecrets]` in `user.toml`, and add the values with `sops`. Set the flag, `git add` the host file and deploy the host yourself.

## Secrets

`runpod-api-key: <read-only-api-key>` and/or `salad-api-key: <api-key>` in the user's SOPS file.

## Security risks

Provider keys may permit more than reading. Create them with the narrowest scope the provider offers.
