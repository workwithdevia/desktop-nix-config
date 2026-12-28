# Host inventory

Generated from `hosts/<host>/host.toml` and checked against `nixosConfigurations`. Do not edit by hand; run `make host-inventory-update`.

| Host      | Roles             | System       | Users         | Default profile | Features                                                                                                                                             |
| --------- | ----------------- | ------------ | ------------- | --------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------- |
| `desktop` | desktop, embedded | x86_64-linux | workwithdevia | Development     | agrolab, auditd, cachyosKernel, droidcam, embeddedUdev, gitlabRunner, gpuRemote, intelGraphics, intelPowerLimits, irqbalance, realtekALC897, winapps |
| `laptop`  | laptop            | x86_64-linux | operator      | SecurityAudit   | realtekALC897, rtl8723deMonitor                                                                                                                      |
