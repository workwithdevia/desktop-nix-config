{
  pkgs,
  declarations,
}: let
  agePluginSshagent = pkgs.callPackage ../modules/secrets/age-plugin-sshagent.nix {};
  declarationsFlake = toString declarations;
in {
  age-plugin-sshagent = agePluginSshagent;

  create-host-bootstrap = pkgs.writeShellApplication {
    name = "create-host-bootstrap";
    runtimeInputs = [
      agePluginSshagent
      pkgs.age
      pkgs.coreutils
      pkgs.gawk
      pkgs.gnugrep
      pkgs.git
      pkgs.gnused
      pkgs.nix
      pkgs.openssh
      pkgs.sops
      pkgs.ssh-to-age
      pkgs.yq-go
    ];
    runtimeEnv.IMPLEMENTATION_ROOT = "${../.}";
    runtimeEnv.NIX_HOSTS_ROOT = declarationsFlake;
    runtimeEnv.NIX_FLAKE_REF = declarationsFlake;
    text = builtins.readFile ../scripts/secrets/create-host-bootstrap.sh;
  };

  deploy-host-bootstrap = pkgs.writeShellApplication {
    name = "deploy-host-bootstrap";
    runtimeInputs = [
      agePluginSshagent
      pkgs.age
      pkgs.coreutils
      pkgs.gawk
      pkgs.git
      pkgs.jq
      pkgs.nix
      pkgs.openssh
      pkgs.ssh-to-age
      pkgs.yq-go
    ];
    runtimeEnv.IMPLEMENTATION_ROOT = "${../.}";
    runtimeEnv.NIX_HOSTS_ROOT = declarationsFlake;
    runtimeEnv.NIX_FLAKE_REF = declarationsFlake;
    text = builtins.readFile ../scripts/secrets/deploy-host-bootstrap.sh;
  };

  # ==========================================================
  # CHECK HOST
  # ==========================================================
  check-host = pkgs.writeShellApplication {
    name = "check-host";
    runtimeInputs = [pkgs.nix];
    runtimeEnv.NIX_FLAKE_REF = declarationsFlake;
    text = ''
      host="''${1:-desktop}"
      exec nix \\
        --extra-experimental-features "nix-command flakes" \\
        build \\
        --print-out-paths \\
        "''${NIX_FLAKE_REF}#nixosConfigurations.''${host}.config.system.build.toplevel" \\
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
      pkgs.gawk
      pkgs.git
      pkgs.gnugrep
      pkgs.gnused
      pkgs.jq
      pkgs.nix
      pkgs.nixos-install
      pkgs.openssh
      pkgs.sops
      pkgs.ssh-to-age
      pkgs.util-linux
      pkgs.yq-go
    ];
    runtimeEnv.VERIFY_PASSWORD_SCRIPT = "${../scripts/secrets/verify-user-password.sh}";
    runtimeEnv.SET_ENVIRONMENTS_SCRIPT = "${../scripts/set-environments.sh}";
    text = builtins.readFile ../scripts/install.sh;
  };
}
