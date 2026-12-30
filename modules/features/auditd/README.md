# auditd

Kernel audit logging.

Disabled unless `host.toml` or one of its roles enables it. Typed settings are
declared in [default.nix](./default.nix); see [example.toml](./example.toml).

## Manual steps

Set the flag, `git add` the host file and deploy the host yourself.

## Secrets

None.

## Security risks

Audit logs grow and can record command arguments. The `desktop` and `security` roles enable this feature; set it to `false` to opt out.
