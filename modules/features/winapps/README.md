# winapps

Installs WinApps and its launcher.

Disabled unless `host.toml` or one of its roles enables it. Typed settings are
declared in [default.nix](./default.nix); see [example.toml](./example.toml).

## Manual steps

Provide a Windows VM and a private WinApps configuration outside the repository. Set the flag, `git add` the host file and deploy the host yourself.

## Secrets

RDP password: `<rdp-password>`, kept outside the flake source.

## Security risks

A WinApps configuration stored in the repository would expose its RDP password in the Nix store. The `desktop` role enables this feature.
