# Declarations are copied into the Nix store: no private keys, and secret files
# must be SOPS documents. Only file names are printed, never their contents.
{
  pkgs,
  lib,
  declarations,
}: let
  source = builtins.path {
    name = "declaration-files";
    path = declarations;
    filter = path: _: let
      relative = lib.removePrefix "${toString declarations}/" path;
    in
      builtins.elem (builtins.head (lib.splitString "/" relative))
      ["hosts" "users" "profiles" "roles" "features"];
  };
in
  pkgs.runCommand "declaration-hygiene" {} ''
    cd ${source}
    if grep -rlE -e 'AGE-SECRET-KEY-(PQ-)?1[0-9A-Z]{20,}' \
      -e '-----BEGIN [A-Z ]*PRIVATE KEY-----' .; then
      echo "ERROR: private key material in the files above. Rotate and remove it." >&2
      exit 1
    fi
    while IFS= read -r -d "" file; do
      if ! grep -q '^sops:' "$file"; then
        echo "ERROR: $file has no SOPS metadata; it may be plaintext." >&2
        exit 1
      fi
    done < <(find . -type f -name '*secrets.yaml' -print0)
    touch "$out"
  ''
