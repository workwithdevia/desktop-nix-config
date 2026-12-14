#!/usr/bin/env bash
# Genera el hash de una contraseña y lo guarda cifrado con SOPS.
# La contraseña se lee de la terminal: nunca va en argumentos, archivos ni logs.
set +x
set -Eeuo pipefail
umask 077

die() {
  echo "Error: $*" >&2
  exit 1
}
usage() {
  echo "Uso: $0 --host HOST --user USUARIO --host-pubkey ssh_host_ed25519_key.pub" >&2
  exit 2
}

host="" user="" pubkey=""
while (($#)); do
  (($# >= 2)) || usage
  case "$1" in
    --host) host="$2" ;;
    --user) user="$2" ;;
    --host-pubkey) pubkey="$(realpath -- "$2")" ;;
    *) usage ;;
  esac
  shift 2
done
[[ -n "$host" && -n "$user" && -n "$pubkey" ]] || usage
for cmd in sops ssh-to-age mkpasswd nix git; do
  command -v "$cmd" >/dev/null || die "falta $cmd"
done

cd "$(dirname -- "${BASH_SOURCE[0]}")/../.."
[[ "$host" =~ ^[a-zA-Z0-9-]+$ && -f "hosts/$host/meta.nix" ]] || die "host desconocido: $host"
[[ "$user" =~ ^[a-z_][a-z0-9_-]*$ ]] || die "nombre de usuario inválido"
users="$(nix --extra-experimental-features nix-command eval --json --file "hosts/$host/meta.nix" users)"
[[ "$users" == *"\"$user\""* ]] || die "$user no está en 'users' de hosts/$host/meta.nix"
recipient="$(ssh-to-age -i "$pubkey")"
[[ "$recipient" =~ ^age1[0-9a-z]+$ ]] || die "clave pública de host inválida"

file="hosts/$host/system-secrets.yaml"
identity="$HOME/.config/sops/age/nix.age-plugin-sshagent.identity"
if [[ -z "${SOPS_AGE_KEY_FILE:-}" && -r "$identity" ]]; then
  export SOPS_AGE_KEY_FILE="$identity"
fi

read -rsp "Contraseña nueva para $user@$host: " password </dev/tty
echo >&2
read -rsp "Repítela: " confirm </dev/tty
echo >&2
[[ "$password" == "$confirm" ]] || die "no coinciden"
((${#password} >= 8)) || die "usa al menos 8 caracteres"
# printf es un builtin: la contraseña solo viaja por una tubería.
hash="$(printf '%s\n' "$password" | mkpasswd --method=yescrypt --stdin)"
unset password confirm
# shellcheck disable=SC2016 # literal: prefijo de un hash yescrypt
[[ "$hash" == '$y$'* ]] || die "mkpasswd no produjo un hash yescrypt"

# 1. Regla en .sops.yaml: tu clave de edición + la del host.
rule="hosts/$host/system-secrets\\.yaml\$"
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
RULE="  - path_regex: $rule" RECIPIENT="$recipient" awk '
  skip && /^  - path_regex:/ { skip = 0 }
  $0 == ENVIRON["RULE"] { skip = 1 }
  skip { next }
  { print }
  $0 == "creation_rules:" {
    print ENVIRON["RULE"]
    print "    key_groups:"
    print "      - age:"
    print "          - *desktop-agent"
    print "          - " ENVIRON["RECIPIENT"]
  }
' .sops.yaml >"$tmp"
grep -qF "$recipient" "$tmp" || die "no pude actualizar .sops.yaml"
cat "$tmp" >.sops.yaml

# 2. Solo el hash, cifrado.
if [[ -f "$file" ]]; then
  sops updatekeys --yes "$file"
  printf '"%s"' "$hash" | sops set --value-stdin "$file" "[\"users\"][\"$user\"][\"password-hash\"]"
else
  printf 'users:\n  %s:\n    password-hash: "%s"\n' "$user" "$hash" |
    sops encrypt --filename-override "$file" --input-type yaml --output-type yaml /dev/stdin >"$tmp"
  cat "$tmp" >"$file"
fi
unset hash
chmod 0644 "$file"

# 3. Destinatario del host, para que Nix lo compruebe al evaluar.
if grep -q '^  hostAgeRecipient = ' "hosts/$host/meta.nix"; then
  sed -i "s|^  hostAgeRecipient = .*|  hostAgeRecipient = \"$recipient\";|" "hosts/$host/meta.nix"
else
  sed -i "/^  stateVersion = /a\\  hostAgeRecipient = \"$recipient\";" "hosts/$host/meta.nix"
fi

# Los flakes solo ven archivos registrados en git (no hace commit).
git add -- .sops.yaml "$file" "hosts/$host/meta.nix"
echo "Listo: $file contiene el hash cifrado de $user. Revisa 'git diff --cached' y haz commit."
