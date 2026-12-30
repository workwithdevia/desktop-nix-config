# Personal declarations repository

Machines, users and personal choices live here. The reusable NixOS and Home
Manager implementation stays in the core, `desktop-nix-config`.

## Layout

| Path                                | Content                                       |
| ----------------------------------- | --------------------------------------------- |
| `hosts/<host>/host.toml`            | Roles, features, settings, monitors, keyboard |
| `hosts/<host>/*.nix`, `disko/`      | Hardware and disks                            |
| `hosts/<host>/persisted-paths.json` | Persistence snapshot                          |
| `hosts/<host>/*secrets.yaml`        | SOPS ciphertext only                          |
| `users/<user>/user.toml`            | Account, secret names, identity reference     |
| `users/<user>/home.nix`             | Optional Home Manager preferences             |
| `profiles/<name>/default.nix`       | Optional personal work profiles               |
| `features/<name>/`, `roles/<name>/` | Optional personal features and roles          |

Personal directories can add names, never redefine core ones.

## Bootstrap

1. `nix flake init -t github:workwithdevia/desktop-nix-config#declarations`
2. Clone or keep this repository under `~/repos`, which is persisted. A checkout
   elsewhere in a tmpfs home is lost on reboot.
3. Copy `hosts/`, `users/` and `.sops.yaml` from the current repository, or
   create a user and run `nix run .#new-host -- --help`.
4. `git add` the files, then `nix flake check`. Commit `flake.lock`.

## Identity and secrets

Set exactly one of these in `[sops]` of `user.toml`:

- `identity = "_shared/nix.age-plugin-sshagent.identity"`: a path relative to
  `users/`. An age-plugin-sshagent identity holds a key fingerprint and a salt,
  not a private key, so it may be tracked. It is still metadata.
- `identityFile = "/persist/identities/<user>.identity"`: an absolute path read
  only at run time. Provision it yourself, outside any flake, with mode 0400 and
  owned by the user. Use this for anything that must not reach the Nix store.

In both cases `fingerprint` names the SSH key that sops-nix waits for in the
agent. Never store an `AGE-SECRET-KEY`, an SSH private key or plaintext secrets
in this repository: the whole flake source is copied into the Nix store. The
`declaration-hygiene` check catches common mistakes, but only after the copy, so
rotate any key that it reports.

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
