# Refactorización: decisiones operativas pendientes

Este registro separa los cambios seguros y declarativos de las operaciones que
requieren una decisión humana, credenciales, datos de hardware o una estrategia
de despliegue. No representa autorización para ejecutarlas.

## P0 — GitLab Runner

- El estado inspeccionado muestra el servicio y el registro ejecutándose como
  `root`, executor `shell` y cuenta `gitlab-runner` con `wheel`/sudo.
- El servicio consume un token de Home Manager bajo `/run/user/1000`.
- No cambiar automáticamente el usuario del runner hasta diseñar el reemplazo
  del mecanismo de despliegue privilegiado. Un runner no-root necesita un
  contrato de build con `nix-users` y una interfaz de deploy restringida a
  unidades/hosts concretos; no debe recibir sudo genérico ni `nixos-rebuild`.
- Migrar el token a SOPS de NixOS requiere definir recipients age del host,
  re-cifrar el secreto y acordar rotación del token de autenticación de GitLab.

## P1 — Audio por hardware

- La migración separa PipeWire genérico del perfil Realtek ALC897.
- Se conserva temporalmente `features.realtekALC897 = true` en ambos hosts para
  no retirar silenciosamente configuraciones actuales. Verificar el codec real
  de cada equipo y desactivar la característica donde no corresponda.

## P1 — Waydroid

- `waydroid_script` se descarga desde la rama mutable del repositorio remoto.
- Antes de fijarla, seleccionar y revisar un commit upstream; registrar revisión
  inmutable y checksum verificable. No actualizar automáticamente el repositorio
  durante el arranque del servicio.
- Mantener la inicialización y las operaciones sobre Android como acciones
  explícitas; no ejecutarlas durante `nixos-rebuild`.

## P1 — Persistencia

- Investigar el montaje DMS documentado en `ROADMAP.md`.
- Comparar rutas existentes y enlaces simbólicos; respaldar datos antes de
  migrar o eliminar cualquier ruta de `/persist`.

## P2 — Dependencias

- Auditar inputs antiguos por consumidores reales antes de eliminarlos.
- No actualizar `flake.lock` como parte de esta refactorización.

## P2 — DVWA

- La imagen `vulnerables/web-dvwa` queda fijada por digest para reproducibilidad,
  pero Docker Hub indica que fue publicada hace aproximadamente ocho años.
- Evaluar por separado una migración al proyecto/mantenedor actual de DVWA;
  requiere probar que conserva el flujo del laboratorio.

## Límites operativos

- Nunca descifrar, imprimir ni versionar valores secretos.
- No activar hosts, cambiar generaciones, ejecutar GC ni iniciar contenedores.
- Mantener despliegues separados de los jobs de build y validación.
