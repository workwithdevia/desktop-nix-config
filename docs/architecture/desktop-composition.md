# Composición de escritorios

`hosts/<host>/meta.nix` se valida con `flake/meta-schema.nix`.

| Campo                | Elige                     | Vive en                         |
| -------------------- | ------------------------- | ------------------------------- |
| `role`               | Forma física              | `modules/roles/<role>/`         |
| `desktop`            | Composición de escritorio | `modules/desktop/compositions/` |
| `users`              | Cuentas y preferencias    | `users/<usuario>/`              |
| `features`           | Capacidades opcionales    | `modules/features/<nombre>/`    |
| `defaultWorkProfile` | Modo de trabajo           | `modules/roles/common/`         |

`primaryUser` (uno de `users`) es la cuenta del greeter y de AgroLab.

`nix flake check` compara las rutas persistidas de cada host con
`hosts/<host>/persisted-paths.json`. Tras un cambio intencional:
`make persistence-update`.

`displays` y `keyboard` se escriben una vez; cada compositor los traduce.

- Roles y composiciones comparten contrato: `default.nix` con `{ nixos; home; }`.
- El rol fija hechos neutros (`my.desktop.hasBattery`, `my.desktop.touchpad`).
- `modules/desktop/{sway,niri,dux,common}`: componentes. No se importan entre sí,
  salvo contratos de `common`.
- `modules/desktop/<componente>/options.nix`: preferencias declaradas en todos los
  hosts, para que un usuario las fije aunque el host use otro escritorio.
- Cada componente declara su persistencia en `my.persistence`.

## Añadir piezas

- Escritorio: crea la composición y declara `my.desktop.sshAgentSocket` en NixOS
  y Home Manager. `nix flake check` genera `composition-<nombre>`.
- Feature: `modules/features/<nombre>/default.nix` con
  `{ description; nixos ? []; home ? []; }`. Sus módulos se importan en todos los
  hosts y deben activarse solo con `hostMetadata.features.<nombre>`.
- Host: `nix run .#new-host -- <nombre> --role <rol> --desktop <comp> --user <u>`.

## Diferencias de `niri-dux` frente a `sway-dux`

No replica el modo resize, `focus parent`, el cambio de layout ni el atajo de
cheatsheets (`Ctrl+G`, depende de `swaymsg`).
