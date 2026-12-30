# Composition of a host

`hosts/<host>/host.toml` is validated by `flake/meta-schema.nix`. Unknown keys
and invalid values stop evaluation.

- `roles`: at most one form factor (`desktop`, `laptop`) plus any functional
  role (`embedded`, `security`). Roles enable features; `[features]` in
  `host.toml` overrides them.
- `[desktop]`: `compositors` accepts `sway`, `niri`, or both; `shell` accepts
  `dux` or `gpui`. This enables `sway-dux`, `sway-gpui`, `niri-dux`, and
  `niri-gpui` without coupling the shell to a compositor.
- `[profiles]`: `build` lists the work profiles, `default` is the base system.
- `[features]` turns on `modules/features/<name>/`; `[settings.<name>]` sets its
  parameters.
- `[boot]`, `[tuning]`, `timeZone`: plain host settings.

Components in `modules/desktop/{sway,niri,dux,common}` do not import each other,
except for `common` contracts. Each declares its persistence in
`my.persistence`.

`nix flake check` compares persisted paths with
`hosts/<host>/persisted-paths.json`. After an intentional change, run
`make persistence-update`.

## Adding pieces

- Host: `nix run .#new-host -- <name> --role <role> --compositor sway --shell gpui --user <u>`; repeat `--compositor` to install both.
- User: copy `templates/user/user.toml` to `users/<name>/user.toml`.
- Feature: `modules/features/<name>/default.nix` with
  `{ description; options; nixos; home; }`, enabled only through
  `hostMetadata.features.<name>`.
- Role: `modules/roles/<name>/default.nix` with
  `{ kind; description; features; nixos; home; }`.
