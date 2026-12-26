# Refactor: pending operational decisions

This record separates safe, declarative changes from operations that
require a human decision, credentials, hardware data or a deployment
strategy. It does not authorize running them.

## P0 — GitLab Runner

- The inspected state shows the service and registration running as
  `root`, `shell` executor and a `gitlab-runner` account with `wheel`/sudo.
- The service consumes a Home Manager token under `/run/user/1000`.
- Do not change the runner user automatically until the replacement of the
  privileged deployment mechanism is designed. A non-root runner needs a
  build contract with `nix-users` and a deploy interface restricted to
  specific units/hosts; it must not get generic sudo or `nixos-rebuild`.
- Moving the token to NixOS SOPS requires defining host age recipients,
  re-encrypting the secret and agreeing on a GitLab authentication token rotation.

## P1 — Hardware audio

- The migration separates generic PipeWire from the Realtek ALC897 profile.
- `features.realtekALC897 = true` is temporarily kept on both hosts so current
  configurations are not silently removed. Check the real codec of each
  machine and disable the feature where it does not apply.

## P1 — Waydroid

- `waydroid_script` is downloaded from the mutable branch of the remote repository.
- Before pinning it, select and review an upstream commit; record an immutable
  revision and a verifiable checksum. Do not update the repository automatically
  when the service starts.
- Keep initialization and Android operations as explicit actions; do not run
  them during `nixos-rebuild`.

## P1 — Persistence

- Investigate the DMS mount documented in `ROADMAP.md`.
- Compare existing paths and symlinks; back up data before migrating or
  removing any path in `/persist`.

## P2 — Dependencies

- Audit old inputs for real consumers before removing them.
- Do not update `flake.lock` as part of this refactor.

## P2 — DVWA

- The `vulnerables/web-dvwa` image is pinned by digest for reproducibility,
  but Docker Hub says it was published about eight years ago.
- Evaluate a migration to the current DVWA project/maintainer separately;
  it requires testing that the lab workflow is preserved.

## Operational limits

- Never decrypt, print or version secret values.
- Do not activate hosts, change generations, run GC or start containers.
- Keep deployments separate from build and validation jobs.
