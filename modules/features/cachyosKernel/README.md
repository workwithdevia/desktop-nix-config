# cachyosKernel

CachyOS kernel from the `nix-cachyos-kernel` input (x86-64-v3, LTO).

Disabled unless `host.toml` or one of its roles enables it. Typed settings are
declared in [default.nix](./default.nix); see [example.toml](./example.toml).

## Manual steps

Set the flag, `git add` the host file and deploy the host yourself. Keep a previous boot generation until the new kernel is confirmed.

## Secrets

None.

## Security risks

Needs an x86-64-v3 CPU. A third-party overlay and binary cache are part of the trust base; a cache miss compiles a kernel.
