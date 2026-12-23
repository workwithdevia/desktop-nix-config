#!/usr/bin/env bash
# Crea hosts/<nombre> desde templates/host. No hace 'git add' ni commit.
set -Eeuo pipefail

die() {
  echo "Error: $*" >&2
  exit 1
}
usage() {
  cat <<'USAGE'
Uso: new-host NOMBRE --role ROL --desktop COMPOSICION --user USUARIO
              [--hardware hardware-configuration.nix] [--state-version 26.11]
USAGE
}

name="" role="" desktop="" user="" hardware="" state_version="26.11"
while (($#)); do
  case "$1" in
    -h | --help)
      usage
      exit 0
      ;;
    --role | --desktop | --user | --hardware | --state-version)
      (($# >= 2)) || die "falta el valor de $1"
      case "$1" in
        --role) role="$2" ;;
        --desktop) desktop="$2" ;;
        --user) user="$2" ;;
        --hardware) hardware="$(realpath -- "$2")" ;;
        --state-version) state_version="$2" ;;
      esac
      shift 2
      ;;
    -*) die "opción desconocida: $1" ;;
    *)
      [[ -z "$name" ]] || die "solo un nombre de host"
      name="$1"
      shift
      ;;
  esac
done
[[ -n "$name" && -n "$role" && -n "$desktop" && -n "$user" ]] || {
  usage >&2
  exit 2
}

root="$(git rev-parse --show-toplevel)" || die "ejecuta dentro del repositorio"
cd "$root"
[[ "$name" =~ ^[a-zA-Z][a-zA-Z0-9-]*$ ]] || die "nombre de host inválido: $name"
[[ ! -e "hosts/$name" ]] || die "hosts/$name ya existe"
[[ "$role" != common && "$role" =~ ^[a-z0-9-]+$ && -f "modules/roles/$role/default.nix" ]] || die "rol desconocido: $role"
[[ "$desktop" =~ ^[a-z0-9-]+$ && -f "modules/desktop/compositions/$desktop/default.nix" ]] || die "composición desconocida: $desktop"
[[ "$user" =~ ^[a-z_][a-z0-9_-]*$ && -f "users/$user/account.nix" ]] || die "usuario desconocido: $user"
[[ "$state_version" =~ ^[0-9]{2}\.[0-9]{2}$ ]] || die "state-version inválida"
[[ -z "$hardware" || -r "$hardware" ]] || die "no puedo leer $hardware"

mkdir "hosts/$name"
for file in meta.nix configuration.nix; do
  sed -e "s/@role@/$role/g" -e "s/@desktop@/$desktop/g" -e "s/@user@/$user/g" \
    -e "s/@stateVersion@/$state_version/g" "templates/host/$file" >"hosts/$name/$file"
done
if [[ -n "$hardware" ]]; then
  cp -- "$hardware" "hosts/$name/hardware-configuration.nix"
else
  printf '# Sustituye por: nixos-generate-config --show-hardware-config\n{}\n' >"hosts/$name/hardware-configuration.nix"
fi

cat <<NEXT
Creado hosts/$name. El flake no lo ve hasta que hagas 'git add'.
Antes de añadirlo:
  1. Hardware y discos: / y /persist (con neededForBoot); disko es opcional.
  2. Monitores y teclado en hosts/$name/meta.nix.
  3. Crea hosts/$name/secrets.yaml con sops (añade su regla en .sops.yaml).
  4. git add hosts/$name
  5. scripts/secrets/set-user-password.sh --host $name --user $user --host-pubkey <clave.pub>
  6. make persistence-update && git add hosts/$name/persisted-paths.json
NEXT
