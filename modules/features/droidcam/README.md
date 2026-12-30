# droidcam

Uses a phone as a webcam through DroidCam.

Disabled unless `host.toml` or one of its roles enables it. Typed settings are
declared in [default.nix](./default.nix); see [example.toml](./example.toml).

## Manual steps

Set the flag, `git add` the host file and deploy the host yourself. Install and start the DroidCam app on the phone. Set `network.droidcamAddress`.

## Secrets

None.

## Security risks

The video stream crosses the local network unauthenticated. Use a trusted network.
