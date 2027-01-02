# Personal declarations repository

Machines, users and personal choices live here. The reusable NixOS and Home
Manager implementation stays in the core, `desktop-nix-config`.

## Layout

| Path                                | Content                                            |
| ----------------------------------- | -------------------------------------------------- |
| `hosts/<host>/host.toml`            | Roles, profiles, user settings, monitors, keyboard |
| `hosts/<host>/persisted-paths.json` | Persistence snapshot                               |
| `hosts/<host>/*secrets.yaml`        | SOPS ciphertext only                               |
| `users/<user>/user.toml`            | Account, secret names, personal preferences        |
| `identities/administration/`        | Public Bitwarden age-plugin descriptor             |

Host-specific hardware and disks stay in the core repository under `modules/`.
Host-user identity mode and optional Dux plugins are data in
`[userSettings.<user>]` in `host.toml`; implementations remain in the core.
Work profiles select application package sets, not hardware, services or
desktop plugin capabilities.

## Bootstrap

1. `nix flake init -t github:workwithdevia/desktop-nix-config#declarations`
2. Clone or keep this repository under `~/repos`, which is persisted. A checkout
   elsewhere in a tmpfs home is lost on reboot.
3. Copy `hosts/`, `users/`, `identities/` and `.sops.yaml` from the current
   repository, or run `nix run .#new-host -- --help` to see the host generator options. When
   creating a host from this separate declarations repository, pass
   `--implementation-root` pointing to the core repository so generated Nix
   modules stay in `modules/hosts/`. The command only previews by default;
   include `--apply` to create the files. Provide `--host-age-recipient` from
   `ssh-to-age -i /path/to/ssh_host_ed25519_key.pub`.
4. `git add` the files, then `nix flake check`. Commit `flake.lock`.

## Identity and secrets

Configure SOPS per host-user relationship under `[userSettings.<user>.sops]`
in `hosts/<host>/host.toml`:

- `mode = "physical"` with `sshPrivateKey = "/home/<user>/.ssh/sops_ed25519"`
  uses that host user's physical SSH key at runtime. Nix never reads it.
- `mode = "bitwarden"` with
  `identityDescriptor = "administration/bitwarden.age-plugin-sshagent.identity"`
  uses the administration SSH-agent identity. The Dux Bitwarden plugin and
  `enableBitwardenAgent = true` must be declared together.

`identityDescriptor` is public age-plugin metadata, not a private key. Keep it
under `identities/`; its fingerprint names the SSH key that sops-nix checks.
Never store an `AGE-SECRET-KEY`, an SSH private key or plaintext secrets in
this repository: the whole flake source is copied into the Nix store. The
`declaration-hygiene` check catches common mistakes, but only after the copy,
so rotate any key that it reports.

The host-user `[userSettings.<user>.desktop.dux].plugins` list selects optional
integrations, including Bitwarden, Docker Manager and Screen Capture Toolbar.
An omitted plugin is not installed for that host, and its widgets and plugin
settings are removed for that user.

Add your own editing key to `.sops.yaml`. `nix run .#set-user-password` uses the
anchor `&desktop-agent` or `&editor`; override it with `SOPS_EDITOR_ANCHOR`.
Moving encrypted files does not require re-encryption if the recipients stay.

## Risks

- Keep this repository private: it holds user names, public keys, addresses and
  hardware details.
- Anyone who can use your SSH agent can derive the age identity. Do not forward
  the agent to untrusted hosts.
- The core revision is pinned by `flake.lock`. Run `nix flake check` after each
  deliberate `nix flake update core`.
