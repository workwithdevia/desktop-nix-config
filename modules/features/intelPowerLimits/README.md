# intelPowerLimits

Intel RAPL power limits and HWP energy preference.

Disabled unless `host.toml` or one of its roles enables it. Typed settings are
declared in [default.nix](./default.nix); see [example.toml](./example.toml).

## Manual steps

Check the limits of the CPU, cooler and board first. Set the flag, `git add` the host file and deploy the host yourself.

## Secrets

None.

## Security risks

Excessive limits cause heat and instability. Settings apply at boot.
