# gitlabRunner

Unprivileged GitLab Runner with the shell executor.

Disabled unless `host.toml` or one of its roles enables it. Typed settings are
declared in [default.nix](./default.nix); see [example.toml](./example.toml).

## Manual steps

Register a runner in GitLab, then store its authentication token with `sops` in `hosts/<host>/system-secrets.yaml`, encrypted for your editing key and the host recipient. Set the flag, `git add` the host file and deploy the host yourself.

## Secrets

`gitlab/runner_token: <runner-authentication-token>` in `hosts/<host>/system-secrets.yaml`.

## Security risks

The shell executor runs job code directly on the host. Accept jobs from trusted projects and protected branches only.
