# persistAudit

Adds `persist-audit`, a read-only report of files that persistence does not cover.

Disabled unless `host.toml` or one of its roles enables it. Typed settings are
declared in [default.nix](./default.nix); see [example.toml](./example.toml).

## Manual steps

Set the flag, `git add` the host file and deploy the host yourself. Then run `persist-audit` as your user.

## Secrets

None.

## Security risks

The report prints file names, which may be sensitive: review it before sharing. It never reads file contents and changes nothing.
