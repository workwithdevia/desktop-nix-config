# GitLab Runner — security migration

The new Runner is opt-in per host (`features.gitlabRunner = true`) and uses the native NixOS module with a `glrt-` runner authentication token delivered through system SOPS. The execution user does not belong to `wheel`, has no sudo rules and is not a Nix `trusted-users` member. The daemon only allows `root`, the users declared in the host inventory and the Runner account; the socket uses the daemon access control, not an assumed `nix-users` group.

## Provisioning required on each machine

1. Run `scripts/secrets/host-age-recipient.sh` locally. The age recipient is public; never copy the host private key.
2. Add a separate SOPS rule for `hosts/<host>/system-secrets.yaml`, with the host recipient and the administrative recipient. Do not add the host recipient to the Home Manager `hosts/<host>/secrets.yaml`.
3. Create `system-secrets.yaml` as a new file with `sops` and store only system secrets there, starting with `gitlab/runner_token`. Do not re-encrypt or reuse the Home Manager file.
4. Create a `glrt-` token exclusive to the machine runner and store `gitlab/runner_token` in the new file with `sops`.
5. Configure the runner in GitLab as protected, locked to the project and with its neutral tags. With authentication tokens, tags are managed in GitLab; a local `tagList` does not register tags.
6. Enable `features.gitlabRunner = true` only on machines that must run trusted jobs.
7. Evaluate and build the configuration before activating it.

CI deploy jobs remain blocked. Do not grant `sudo nixos-rebuild` to the Runner user. Deployment needs an independent, limited mechanism.

## Limits

The `shell` executor runs code directly on the host as the Runner user and offers limited isolation. Use it only for trusted code; for untrusted contributions, use an isolated/ephemeral runner.

Access to `/run/secrets` and the template is limited to the service user and group. Encrypted files are not decrypted during Nix evaluation.
