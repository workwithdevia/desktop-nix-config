# Neutralización de identificadores y migración de identidad

## Convenciones públicas nuevas

- Hosts: `desktop` y `laptop`.
- Usuario declarativo: `operator`.
- Nombre Git declarativo: `NixOS Maintainer`.
- Correo Git de ejemplo: `nixos@example.invalid`.

El script cambia rutas y referencias del repositorio. No cambia el usuario de la sesión que está ejecutándose, no mueve datos persistentes, no cambia claves SSH y no reescribe el historial Git.

## Antes de activar la nueva configuración

**No ejecutar `nixos-rebuild switch` inmediatamente después de esta refactorización.** El nombre del usuario, su home y los nombres de host cambian en la configuración declarativa.

1. Confirmar qué cuenta tiene UID 1000 y cuál es su directorio persistente real.
2. Hacer un backup verificable de todos los datos persistentes del usuario. El home visible puede ser tmpfs; no asumir que copiar `/home` es suficiente.
3. Confirmar cómo `environment.persistence` materializa el directorio de usuario y copiar los datos al destino nuevo preservando ACL, xattrs, hardlinks, ownership y permisos (`rsync -aHAX --numeric-ids`).
4. Revisar espacio disponible y comparar tamaños/conteos antes y después. No borrar la ubicación antigua hasta probar login y aplicaciones con la nueva cuenta.
5. Tener acceso físico/consola y una generación arrancable disponible antes de cambiar el nombre de la cuenta o hostname.
6. Actualizar alias SSH, inventario externo y nombres/tags de runners en GitLab para los hosts nuevos.
7. Validar con `nix flake check --no-build` y construir cada host; la activación se realiza manualmente y por separado.

## Secretos cifrados

Los archivos cifrados por host se renombran junto con las carpetas, pero su contenido cifrado no se modifica. Revisar las reglas de `.sops.yaml`; no actualizar recipients ni re-encriptar automáticamente. La provisión de identidades age de sistema y tokens de runner es una tarea separada.

## Límites de privacidad fuera del árbol fuente

Este cambio no altera `.git/config`, remotos, ramas, reflogs ni autores históricos de commits. El namespace del proveedor donde está alojado el repositorio tampoco lo puede ocultar un cambio de archivos: para retirar ese identificador de la URL pública, transferir el repositorio a una organización/cuenta neutral y actualizar el remoto por separado. Una limpieza del historial requeriría una operación explícita, coordinada y disruptiva; no se realiza aquí.

La clave SSH pública autorizada se conserva para no provocar una pérdida de acceso remoto. Solo se neutraliza su comentario; si también se desea retirar la clave pública del repositorio, diseñar primero un mecanismo alternativo de autorización.
