# Identifier neutralization and identity migration

## New public conventions

- Hosts: `desktop` and `laptop`.
- Declarative user: `operator`.
- Declarative Git name: `NixOS Maintainer`.
- Example Git email: `nixos@example.invalid`.

The script changes repository paths and references. It does not change the user of the running session, move persistent data, change SSH keys or rewrite Git history.

## Before activating the new configuration

**Do not run `nixos-rebuild switch` right after this refactor.** The user name, its home and the host names change in the declarative configuration.

1. Confirm which account has UID 1000 and what its real persistent directory is.
2. Make a verifiable backup of all persistent user data. The visible home may be tmpfs; do not assume copying `/home` is enough.
3. Confirm how `environment.persistence` materializes the user directory and copy the data to the new destination preserving ACLs, xattrs, hardlinks, ownership and permissions (`rsync -aHAX --numeric-ids`).
4. Check free space and compare sizes/counts before and after. Do not delete the old location until login and applications work with the new account.
5. Have physical/console access and a bootable generation available before changing the account name or hostname.
6. Update SSH aliases, external inventory and runner names/tags in GitLab for the new hosts.
7. Validate with `nix flake check --no-build` and build each host; activation is done manually and separately.

## Encrypted secrets

The encrypted per-host files are renamed along with their folders, but their encrypted content is not modified. Review the `.sops.yaml` rules; do not update recipients or re-encrypt automatically. Provisioning system age identities and runner tokens is a separate task.

## Privacy limits outside the source tree

This change does not alter `.git/config`, remotes, branches, reflogs or historical commit authors. A file change cannot hide the provider namespace hosting the repository either: to remove that identifier from the public URL, transfer the repository to a neutral organization/account and update the remote separately. Cleaning the history would require an explicit, coordinated and disruptive operation; it is not done here.

The authorized public SSH key is kept so remote access is not lost. Only its comment is neutralized; if the public key should also be removed from the repository, design an alternative authorization mechanism first.
