#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"
fail=0
if grep -RInE 'gitlab-runner-local|services\.gitlab-runner-local' modules --include='*.nix'; then
  echo "ERROR: quedó wiring del Runner heredado." >&2
  fail=1
fi
runner="modules/features/gitlabRunner/nixos.nix"
for required in 'authenticationTokenConfigFile' 'config.sops.placeholder' 'systemSecretsFile = ../../../hosts' 'sopsFile = systemSecretsFile' 'NoNewPrivileges = true' 'ProtectSystem = "strict"' 'DynamicUser = lib.mkForce false' 'User = cfg.user' 'nix.settings.allowed-users = lib.mkAfter'; do
  grep -Fq "$required" "$runner" || {
    echo "ERROR: falta $required" >&2
    fail=1
  }
done
grep -Fq 'hostMetadata.users or []' modules/nixos/core/nix-daemon-access.nix || {
  echo "ERROR: el daemon de Nix no se limita a los usuarios del host" >&2
  fail=1
}
if grep -nE 'User = "root"|Group = "root"|extraGroups = \[ *"(wheel|nix-users)"|NOPASSWD|nixos-rebuild|registration-token|trusted-users.*(gitlab-runner|cfg\.user)' "$runner"; then
  echo "ERROR: el módulo contiene privilegios heredados o registro imperativo." >&2
  fail=1
fi
for dir in modules/home modules/profiles; do
  if [[ -d "$dir" ]] && grep -RInF 'gitlab/runner_token' "$dir" --include='*.nix'; then
    echo "ERROR: token del servicio declarado en Home Manager." >&2
    fail=1
  fi
done
grep -Fq 'inputs.sops-nix.nixosModules.sops' flake/hosts.nix || {
  echo "ERROR: falta SOPS NixOS" >&2
  fail=1
}
grep -Fq 'age.sshKeyPaths' flake/hosts.nix || {
  echo "ERROR: falta identidad age del host" >&2
  fail=1
}
if grep -Fq 'sops.defaultSopsFile' flake/hosts.nix || grep -Fq 'sops.defaultSopsFile' "$runner"; then
  echo "ERROR: los secretos de sistema y Home Manager comparten un default SOPS." >&2
  fail=1
fi
((fail == 0)) || exit 1
echo "OK: módulo Runner no-root, sin sudo ni capacidad declarada de deploy."
echo "Nota: el executor shell sigue teniendo aislamiento limitado y solo admite código confiable."
