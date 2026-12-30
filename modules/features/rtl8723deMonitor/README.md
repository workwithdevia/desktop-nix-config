# rtl8723deMonitor

Monitor-mode helper (`wifi-monitor`) for the RTL8723DE card.

Disabled unless `host.toml` or one of its roles enables it. Typed settings are
declared in [default.nix](./default.nix); see [example.toml](./example.toml).

## Manual steps

Find the interface name with `ip link`. Set the flag, `git add` the host file and deploy the host yourself.

## Secrets

None.

## Security risks

Monitor mode interrupts normal Wi-Fi. Capturing other people's traffic may be illegal; use it only where authorized.
