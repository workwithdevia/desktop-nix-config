# intelGraphics

Intel VA-API video acceleration (`iHD` driver).

Disabled unless `host.toml` or one of its roles enables it. Typed settings are
declared in [default.nix](./default.nix); see [example.toml](./example.toml).

## Manual steps

Set the flag, `git add` the host file and deploy the host yourself.

## Secrets

None.

## Security risks

Sets `LIBVA_DRIVER_NAME=iHD` globally; do not enable on non-Intel GPUs.
