# GitLab Runner — migración de seguridad

El Runner nuevo es opt-in por host (`features.gitlabRunner = true`) y usa el módulo NixOS nativo con un runner authentication token `glrt-` entregado mediante SOPS de sistema. El usuario de ejecución no pertenece a `wheel`, no tiene reglas sudo ni es `trusted-users` de Nix. El daemon permite únicamente `root`, los usuarios declarados en el inventario del host y la cuenta del Runner; el socket usa el control de acceso del daemon, no un grupo `nix-users` supuesto.

## Provisionamiento requerido por cada equipo

1. Ejecutar localmente `scripts/secrets/host-age-recipient.sh`. El recipient age es público; nunca copiar la clave privada del host.
2. Añadir una regla SOPS separada para `hosts/<host>/system-secrets.yaml`, con el recipient del host y el recipient administrativo. No añadir el recipient del host al `hosts/<host>/secrets.yaml` de Home Manager.
3. Crear `system-secrets.yaml` como archivo nuevo mediante `sops` y guardar ahí exclusivamente secretos de sistema, empezando por `gitlab/runner_token`. No re-cifrar ni reutilizar el archivo de Home Manager.
4. Crear un token `glrt-` exclusivo para el runner del equipo y guardar `gitlab/runner_token` en el archivo nuevo con `sops`.
5. Configurar el runner en GitLab como protegido, bloqueado al proyecto y con sus tags neutrales. Con authentication tokens, los tags se gestionan en GitLab; `tagList` local no registra tags.
6. Habilitar `features.gitlabRunner = true` solo en equipos que deban ejecutar jobs confiables.
7. Evaluar y construir la configuración antes de activarla.

Los deploy jobs CI permanecen bloqueados. No conceder `sudo nixos-rebuild` al usuario del Runner. El despliegue debe tener un mecanismo independiente y limitado.

## Límites

El executor `shell` ejecuta código directamente en el host bajo el usuario del Runner y ofrece aislamiento limitado. Usarlo exclusivamente para código confiable; para contribuciones no confiables, utilizar un runner aislado/efímero.

El acceso a `/run/secrets` y la plantilla se limita al usuario y grupo del servicio. Los archivos cifrados no se descifran durante la evaluación Nix.
