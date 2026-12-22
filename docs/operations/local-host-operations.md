# Operaciones locales multi-host

Este repositorio administra computadores físicos NixOS. No administra recursos cloud, hosts de virtualización ni infraestructura on-premise externa. La fuente declarativa es el flake y sus hosts se generan desde `hosts/<host>/meta.nix`.

## Validación rápida

```bash
nix fmt -- --check
statix check
deadnix --fail .
gitleaks dir --redact --no-banner .
nix flake check --no-build
```

## Construcción de todos los hosts

Cada host se expone en `checks.x86_64-linux.host-<nombre>` a partir de `config.system.build.toplevel`. Para construir todos los checks (incluidos los hosts):

```bash
nix flake check --max-jobs 1 --cores 2
```

O ejecutar `scripts/validate-local-hosts.sh --build`.

## Añadir un computador

1. Crear `hosts/<nombre>/meta.nix` con `system`, `role`, `users`, AGE recipient y `features`.
2. Reutilizar `modules/roles/`, una composición de `modules/desktop/` y los usuarios.
3. Declarar opciones nuevas como `mkEnableOption`, sin activar capacidades opcionales en los hosts existentes.
4. Ejecutar `nix flake show`, `nix flake check --no-build` y `nix flake check --max-jobs 1 --cores 2`.
5. Revisar que el check `host-<nombre>` aparezca.

No ejecutar `sudo`, `nixos-rebuild switch` ni `home-manager switch` durante validación o trabajo de agentes.
