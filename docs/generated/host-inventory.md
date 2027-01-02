# Host inventory

Generated from `../desktop-nix-host/hosts/<host>/host.toml` and checked against `nixosConfigurations`. Do not edit by hand; run `make host-inventory-update`.

| Host      | Roles             | Compositors | Shell | System       | Users         | Default profile | Features                                                                                                                                             |
| --------- | ----------------- | ----------- | ----- | ------------ | ------------- | --------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------- |
| `desktop` | desktop, embedded | niri        | dux   | x86_64-linux | workwithdevia | Development     | agrolab, auditd, cachyosKernel, droidcam, embeddedUdev, gitlabRunner, gpuRemote, intelGraphics, intelPowerLimits, irqbalance, realtekALC897, winapps |
| `laptop`  | laptop            | niri        | dux   | x86_64-linux | operator      | SecurityAudit   | realtekALC897, rtl8723deMonitor                                                                                                                      |
