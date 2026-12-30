# irqbalance

Distributes hardware interrupts across CPUs.

Disabled unless `host.toml` or one of its roles enables it. Typed settings are
declared in [default.nix](./default.nix); see [example.toml](./example.toml).

## Manual steps

Set the flag, `git add` the host file and deploy the host yourself.

## Secrets

None.

## Security risks

Can move interrupts that were pinned manually.
