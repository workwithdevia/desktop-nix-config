# Desktop composition

`hosts/<host>/meta.nix` is validated by `flake/meta-schema.nix`.

| Field                | Chooses                  | Lives in                        |
| -------------------- | ------------------------ | ------------------------------- |
| `role`               | Form factor              | `modules/roles/<role>/`         |
| `desktop`            | Desktop composition      | `modules/desktop/compositions/` |
| `users`              | Accounts and preferences | `users/<user>/`                 |
| `features`           | Optional capabilities    | `modules/features/<name>/`      |
| `defaultWorkProfile` | Work mode                | `modules/roles/common/`         |

`primaryUser` (one of `users`) is the greeter and AgroLab account.

`nix flake check` compares the persisted paths of each host with
`hosts/<host>/persisted-paths.json`. After an intentional change:
`make persistence-update`.

`displays` and `keyboard` are written once; each compositor translates them.

- Roles and compositions share a contract: `default.nix` with `{ nixos; home; }`.
- The role sets neutral facts (`my.desktop.hasBattery`, `my.desktop.touchpad`).
- `modules/desktop/{sway,niri,dux,common}`: components. They do not import each
  other, except for `common` contracts.
- `modules/desktop/<component>/options.nix`: preferences declared on every host,
  so a user can set them even if the host uses another desktop.
- Each component declares its persistence in `my.persistence`.
- A package used by a single component lives next to it
  (`modules/desktop/dux/bitwarden-dankbar/`).

## Adding pieces

- Desktop: create the composition and declare `my.desktop.sshAgentSocket` in NixOS
  and Home Manager. `nix flake check` generates `composition-<name>`.
- Feature: `modules/features/<name>/default.nix` with
  `{ description; nixos ? []; home ? []; }`. Its modules are imported on every
  host and must be enabled only through `hostMetadata.features.<name>`.
- Host: `nix run .#new-host -- <name> --role <role> --desktop <comp> --user <u>`.

## How `niri-dux` differs from `sway-dux`

It does not replicate resize mode, `focus parent`, layout switching or the
cheatsheets shortcut (`Ctrl+G`, which depends on `swaymsg`).
