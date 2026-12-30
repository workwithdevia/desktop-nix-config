# android

Android Studio, ADB tooling and emulator acceleration for the primary user.

Disabled unless `host.toml` or one of its roles enables it. Typed settings are
declared in [default.nix](./default.nix); see [example.toml](./example.toml).

## Manual steps

Set the flag, `git add` the host file and deploy the host yourself. Log in again so group membership applies.

## Secrets

None.

## Security risks

Opens the listed TCP ports on every interface. USB debugging grants wide control over a connected device.
