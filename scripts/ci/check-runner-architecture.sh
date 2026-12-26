#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"
fail=0
if grep -RInE 'gitlab-runner-local|services\.gitlab-runner-local' modules --include='*.nix'; then
  echo "ERROR: wiring of the legacy Runner remains." >&2
  fail=1
fi
runner="modules/features/gitlabRunner/nixos.nix"
for required in 'authenticationTokenConfigFile' 'config.sops.placeholder' 'systemSecretsFile = ../../../hosts' 'sopsFile = systemSecretsFile' 'NoNewPrivileges = true' 'ProtectSystem = "strict"' 'DynamicUser = lib.mkForce false' 'User = cfg.user' 'nix.settings.allowed-users = lib.mkAfter'; do
  grep -Fq "$required" "$runner" || {
    echo "ERROR: missing $required" >&2
    fail=1
  }
done
grep -Fq 'hostMetadata.users or []' modules/nixos/core/nix-daemon-access.nix || {
  echo "ERROR: the Nix daemon is not restricted to the host users" >&2
  fail=1
}
if grep -nE 'User = "root"|Group = "root"|extraGroups = \[ *"(wheel|nix-users)"|NOPASSWD|nixos-rebuild|registration-token|trusted-users.*(gitlab-runner|cfg\.user)' "$runner"; then
  echo "ERROR: the module contains legacy privileges or imperative registration." >&2
  fail=1
fi
for dir in modules/home modules/profiles; do
  if [[ -d "$dir" ]] && grep -RInF 'gitlab/runner_token' "$dir" --include='*.nix'; then
    echo "ERROR: service token declared in Home Manager." >&2
    fail=1
  fi
done
grep -Fq 'inputs.sops-nix.nixosModules.sops' flake/hosts.nix || {
  echo "ERROR: NixOS SOPS is missing" >&2
  fail=1
}
grep -Fq 'age.sshKeyPaths' flake/hosts.nix || {
  echo "ERROR: the host age identity is missing" >&2
  fail=1
}
if grep -Fq 'sops.defaultSopsFile' flake/hosts.nix || grep -Fq 'sops.defaultSopsFile' "$runner"; then
  echo "ERROR: system and Home Manager secrets share a SOPS default." >&2
  fail=1
fi
((fail == 0)) || exit 1
echo "OK: non-root Runner module, without sudo or a declared deploy capability."
echo "Note: the shell executor still has limited isolation and only accepts trusted code."
