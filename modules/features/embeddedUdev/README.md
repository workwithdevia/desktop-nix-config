# embeddedUdev

udev rules for ESP32 serial adapters, Picoprobe and DirtyJTAG.

Disabled unless `host.toml` or one of its roles enables it. Typed settings are
declared in [default.nix](./default.nix); see [example.toml](./example.toml).

## Manual steps

Set the flag, `git add` the host file and deploy the host yourself. Replug the device.

## Secrets

None.

## Security risks

The rules grant mode 0666: every local process can access matching devices. The `embedded` role enables this feature.
