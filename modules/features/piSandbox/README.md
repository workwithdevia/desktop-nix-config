# piSandbox

Runs Pi inside Bubblewrap.

Disabled unless `host.toml` or one of its roles enables it. Typed settings are
declared in [default.nix](./default.nix); see [example.toml](./example.toml).

## Manual steps

Set the flag, `git add` the host file and deploy the host yourself. The host must build a work profile that includes the Pi tools.

## Secrets

No new secrets. Review which provider variables are exported before starting the sandbox.

## Security risks

A sandbox reduces exposure but is not a security boundary against a hostile kernel exploit, and network access remains.
