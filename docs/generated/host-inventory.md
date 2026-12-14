# Inventario de hosts

Generado desde `hosts/<host>/meta.nix` y contrastado con `nixosConfigurations`. No editar manualmente; ejecutar `make host-inventory-update`.

| Host          | Rol     | Sistema      | Usuarios      | Perfil por defecto | Características          |
| ------------- | ------- | ------------ | ------------- | ------------------ | ------------------------ |
| `laptop` | laptop  | x86_64-linux | operator | SecurityAudit      | realtekALC897            |
| `desktop`      | desktop | x86_64-linux | operator | Development        | gpuRemote, realtekALC897 |
