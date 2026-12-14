{pkgs}:
pkgs.writeShellApplication {
  name = "nix-config-fmt";

  runtimeInputs = [
    pkgs.alejandra
    pkgs.findutils
    pkgs.prettier
    pkgs.shfmt
  ];

  text = ''
    check=0
    if [[ "''${1:-}" == "--check" ]]; then
      check=1
      shift
    fi

    if (($# > 0)); then
      printf 'Argumento no reconocido: %s\n' "$1" >&2
      exit 2
    fi

    if ((check)); then
      alejandra --check .
      shfmt -d -i 2 -ci scripts scripts/validate-commit-msg
    else
      alejandra .
      shfmt -w -i 2 -ci scripts scripts/validate-commit-msg
    fi

    mapfile -d $'\0' -t document_files < <(
      find . \
        -type d \( -name .git -o -name .direnv -o -name node_modules \) -prune -o \
        -type f \( -name '*.md' -o -name '*.yaml' -o -name '*.yml' \) \
        ! -path './hosts/*/secrets.yaml' \
        ! -path './hosts/*/system-secrets.yaml' \
        -print0
    )

    if ((check)); then
      prettier --check "''${document_files[@]}"
    else
      prettier --write "''${document_files[@]}"
    fi
  '';
}
