# Inventario de hosts

Generado desde `hosts/<host>/meta.nix` y contrastado con `nixosConfigurations`. No editar manualmente; ejecutar `make host-inventory-update`.

| Host      | Rol     | Sistema      | Usuarios      | Perfil por defecto | Características                        |
| --------- | ------- | ------------ | ------------- | ------------------ | -------------------------------------- |
| `desktop` | desktop | x86_64-linux | workwithdevia | Development        | gitlabRunner, gpuRemote, realtekALC897 |
| `laptop`  | laptop  | x86_64-linux | operator      | SecurityAudit      | realtekALC897                          |
