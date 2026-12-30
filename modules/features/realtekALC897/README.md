# realtekALC897

4.0 surround for the Realtek ALC897 codec.

Disabled unless `host.toml` or one of its roles enables it. Typed settings are
declared in [default.nix](./default.nix); see [example.toml](./example.toml).

## Manual steps

Confirm the codec (`grep Codec /proc/asound/card*/codec*`). Set the flag, `git add` the host file and deploy the host yourself.

## Secrets

None.

## Security risks

On other codecs the mixer settings do not apply and audio routing may be wrong.
