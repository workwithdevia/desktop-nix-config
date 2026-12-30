# waydroid

Waydroid Android container with NAT.

Disabled unless `host.toml` or one of its roles enables it. Typed settings are
declared in [default.nix](./default.nix); see [example.toml](./example.toml).

## Manual steps

Set the uplink interface. Optionally place the APK at `/var/lib/waydroid-apks/xuper.apk`. Set the flag, `git add` the host file and deploy the host yourself.

## Secrets

None.

## Security risks

The bootstrap downloads `waydroid_script` from a mutable remote branch and runs it, so results are not reproducible. `waydroid0` is a trusted firewall interface.
