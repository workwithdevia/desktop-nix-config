# Composition of a host

`../desktop-nix-host/hosts/<host>/host.toml` is validated by
`flake/meta-schema.nix`. Unknown keys and invalid values stop evaluation.

- `roles`: at most one form factor (`desktop`, `laptop`) plus any functional
  role (`embedded`, `security`). Roles enable features; `[features]` in
  `host.toml` overrides them.
- `[desktop]`: `compositors` accepts `sway`, `niri`, or both; `shell` accepts
  `dux` or `gpui`. This enables `sway-dux`, `sway-gpui`, `niri-dux`, and
  `niri-gpui` without coupling the shell to a compositor.
- `[desktop].visualProfile`: `effects` or `performance`. The desktop selects
  effects; the laptop selects performance. It gates Niri motion and shadows
  and Dux blur, elevation and motion.
- `[profiles]`: `build` lists the work profiles, `default` is the base system.
- `[features]` turns on `modules/features/<name>/`; `[settings.<name>]` sets its
  parameters.
- `[userSettings.<name>.desktop.dux].plugins` selects optional Dux integrations
  for that user on that host. NixOS installs the union of those selections;
  Home Manager filters each user's plugin settings and bar widgets to match.
  Bitwarden additionally requires
  `[userSettings.<name>.sops].enableBitwardenAgent = true`.
- `[boot]`, `[tuning]`, `timeZone`: plain host settings.

Components in `modules/desktop/{sway,niri,dux,common}` do not import each other,
except for `common` contracts. Each declares its persistence in
`my.persistence`.

Work profiles remain package bundles. Dux plugin dependencies and Niri shortcut
availability are host-user capabilities, so they are declared independently
from Development, Design and SecurityAudit. The Niri-Dux composition owns the
shared DMS IPC shortcuts; its Screen Capture shortcut is emitted only when the
matching plugin is selected.

`nix flake check` compares persisted paths with
`../desktop-nix-host/hosts/<host>/persisted-paths.json`. After an intentional
change, run
`make persistence-update`.

## Adding pieces

- Host: from `~/desktop-nix-host`, run
  `nix run .#new-host -- <name> --role <role> --compositor sway --shell gpui --user <u> --host-age-recipient "$HOST_AGE_RECIPIENT" --implementation-root ../desktop-nix-config`
  to preview generated files; add `--apply` to write them. Repeat
  `--compositor` to install both.
  Set `HOST_AGE_RECIPIENT` to the output of
  `ssh-to-age -i /path/to/ssh_host_ed25519_key.pub` first.
- User: copy `templates/user/user.toml` to
  `../desktop-nix-host/users/<name>/user.toml`, then add
  host-specific SOPS and Dux plugin settings to `[userSettings.<name>]` in
  `host.toml`.
- Feature: `modules/features/<name>/default.nix` with
  `{ description; options; nixos; home; }`, enabled only through
  `hostMetadata.features.<name>`.
- Role: `modules/roles/<name>/default.nix` with
  `{ kind; description; features; nixos; home; }`.
