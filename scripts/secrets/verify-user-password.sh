#!/usr/bin/env bash
# Comprueba que la clave PRIVADA del host, por sí sola, descifra todos los hashes.
# Si esto falla, no despliegues: las cuentas quedarían bloqueadas.
set +x
set -Eeuo pipefail

die() {
  echo "Error: $*" >&2
  exit 1
}
(($# == 2)) || die "uso: $0 HOST /ruta/a/ssh_host_ed25519_key"
host="$1"
key="$(realpath -- "$2")"
[[ -r "$key" ]] || die "no puedo leer $key (¿falta sudo?)"
for cmd in sops ssh-to-age nix; do
  command -v "$cmd" >/dev/null || die "falta $cmd"
done
cd "$(dirname -- "${BASH_SOURCE[0]}")/../.."

nixcmd=(nix --extra-experimental-features nix-command)
recipient="$("${nixcmd[@]}" eval --raw --file "hosts/$host/meta.nix" hostAgeRecipient)"
users="$("${nixcmd[@]}" eval --raw --file "hosts/$host/meta.nix" users \
  --apply 'builtins.concatStringsSep " "')"

empty="$(mktemp -d)"
trap 'rm -rf "$empty"' EXIT
age_key="$(ssh-to-age -private-key -i "$key")"
[[ "$(ssh-to-age -i "$key.pub")" == "$recipient" ]] ||
  die "$key.pub no corresponde a hostAgeRecipient de $host"

for user in $users; do
  hash="$(env -u SOPS_AGE_KEY_FILE -u SSH_AUTH_SOCK HOME="$empty" XDG_CONFIG_HOME="$empty" \
    SOPS_AGE_KEY="$age_key" \
    sops decrypt --extract "[\"users\"][\"$user\"][\"password-hash\"]" "hosts/$host/system-secrets.yaml")" ||
    die "la clave del host no descifra el hash de $user"
  [[ "$hash" =~ ^\$(y|6|2b)\$ ]] || die "el valor de $user no es un hash de contraseña"
  echo "OK: $host puede descifrar el hash de $user"
done
