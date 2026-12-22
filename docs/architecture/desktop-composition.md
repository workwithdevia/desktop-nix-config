# Composición de escritorios

Tres ejes independientes en `hosts/<host>/meta.nix`:

| Campo                | Elige                     | Vive en                         |
| -------------------- | ------------------------- | ------------------------------- |
| `role`               | Forma física              | `modules/roles/<role>/`         |
| `desktop`            | Composición de escritorio | `modules/desktop/compositions/` |
| `defaultWorkProfile` | Modo de trabajo           | `modules/roles/common/`         |

- `modules/desktop/{sway,dux,common}`: componentes. No se importan entre sí, salvo contratos de `common`.
- `modules/desktop/compositions/<nombre>`: ensambla componentes y contiene el código que conoce a varios.
- `users/<usuario>/home.nix`: preferencias (`my.desktop.dux.*`, que requieren una composición con Dux).

Para añadir un escritorio, crea la composición y declara `my.desktop.sshAgentSocket`
en NixOS y en Home Manager; los secretos de usuario dependen de ese contrato.
