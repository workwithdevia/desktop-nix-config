# Host inventory

Generated from `hosts/<host>/meta.nix` and checked against `nixosConfigurations`. Do not edit by hand; run `make host-inventory-update`.

| Host      | Role    | System       | Users         | Default profile | Features                                         |
| --------- | ------- | ------------ | ------------- | --------------- | ------------------------------------------------ |
| `desktop` | desktop | x86_64-linux | workwithdevia | Development     | droidcam, gitlabRunner, gpuRemote, realtekALC897 |
| `laptop`  | laptop  | x86_64-linux | operator      | SecurityAudit   | realtekALC897                                    |
