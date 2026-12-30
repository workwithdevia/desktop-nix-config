{pkgs}: {
  # ==========================================================
  # CHECK HOST
  # ==========================================================

  check-host = pkgs.writeShellApplication {
    name = "check-host";

    runtimeInputs = [
      pkgs.nix
    ];

    text = ''
      host="''${1:-desktop}"

      exec nix \
        --extra-experimental-features "nix-command flakes" \
        build \
        --print-out-paths \
        ".#nixosConfigurations.''${host}.config.system.build.toplevel" \
        --no-link
    '';
  };

  new-host = pkgs.writeShellApplication {
    name = "new-host";

    runtimeInputs = [
      pkgs.coreutils
      pkgs.git
      pkgs.gnused
      pkgs.jq
      pkgs.nix
    ];

    runtimeEnv.NEW_HOST_TEMPLATE = "${../templates/host/host.toml}";

    text = builtins.readFile ../scripts/new-host.sh;
  };

  set-user-password = pkgs.writeShellApplication {
    name = "set-user-password";

    runtimeInputs = [
      pkgs.coreutils
      pkgs.gawk
      pkgs.git
      pkgs.gnugrep
      pkgs.gnused
      pkgs.mkpasswd
      pkgs.nix
      pkgs.sops
      pkgs.ssh-to-age
    ];

    text = builtins.readFile ../scripts/secrets/set-user-password.sh;
  };

  install = pkgs.writeShellApplication {
    name = "install";

    runtimeInputs = [
      pkgs.coreutils
      pkgs.git
      pkgs.nix
      pkgs.nixos-install
    ];

    runtimeEnv.VERIFY_PASSWORD_SCRIPT = "${../scripts/secrets/verify-user-password.sh}";

    text = builtins.readFile ../scripts/install.sh;
  };
}
