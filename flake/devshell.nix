{pkgs}:
pkgs.mkShell {
  packages = with pkgs; [
    # ==========================================================
    # FORMAT & LINT
    # ==========================================================

    alejandra
    deadnix
    gitleaks
    jq
    prettier
    shellcheck
    shfmt
    statix

    # ==========================================================
    # GIT HOOKS & COMMIT VALIDATION
    # ==========================================================

    prek
    commitlint

    # ==========================================================
    # NIX LANGUAGE SERVERS
    # ==========================================================

    nil
    nixd

    # ==========================================================
    # NIX TOOLS
    # ==========================================================

    nix-output-monitor
    nvd

    # ==========================================================
    # BUILD & DEPLOY
    # ==========================================================

    gnumake
    nixos-rebuild
    colmena

    # ==========================================================
    # SECRETS
    # ==========================================================

    sops
    age
    ssh-to-age
  ];

  shellHook = ''
    if [[ $- == *i* ]]; then
      exec zsh
    fi

    echo ""
    echo "❄️  nix-config development environment"
    echo ""

    echo "Available tools:"
    echo "  alejandra  $(alejandra --version 2>/dev/null || true)"
    echo "  statix     $(readlink -f "$(which statix)" 2>/dev/null | sed -n 's|.*/[a-z0-9]\{32\}-statix-\([^/]*\)/bin/statix$|\1|p' || true)"
    echo "  deadnix    $(deadnix --version 2>/dev/null || true)"
    echo "  gitleaks   $(gitleaks version 2>/dev/null || true)"
    echo "  prek       $(prek --version 2>/dev/null || true)"
    echo "  nix        $(nix --version)"
    echo ""
  '';
}
