# Profile: common — Home Manager shared across all hosts
{
  config,
  pkgs,
  lib,
  inputs,
  ...
}: let
  agePluginSshagent = pkgs.callPackage ../../pkgs/age-plugin-sshagent.nix {};

  ageIdentityFile = "${config.home.homeDirectory}/.config/sops/age/nix.age-plugin-sshagent.identity";

  bitwardenSshSocket = "%t/qs-bitwarden-cli/ssh-agent.sock";

  sopsInstallSecrets = import ../../pkgs/sops-install-secrets-patched.nix {
    inherit inputs pkgs;
  };
in {
  imports = [
    ../home
    ../home/packages
    ../home/desktop
  ];

  home.packages = [
    agePluginSshagent
    pkgs.sops
    pkgs.ssh-to-age
  ];

  # Interactive SOPS operations.
  # The Ed25519 private key remains inside the Bitwarden SSH agent.
  home.sessionVariables.SOPS_AGE_KEY_FILE = ageIdentityFile;

  # Public age-plugin-sshagent descriptor (fingerprint + salt).
  # Safe to version: no private key material is stored here.
  home.file.".config/sops/age/nix.age-plugin-sshagent.identity".source =
    ./age/nix.age-plugin-sshagent.identity;

  # SOPS / age configuration.
  sops.age = {
    generateKey = false;

    # Ensure age-plugin-sshagent is available to sops-nix.
    plugins = [
      agePluginSshagent
    ];

    keyFile = ageIdentityFile;

    # Do not convert or import conventional SSH private key files.
    sshKeyPaths = lib.mkForce [];
  };

  sops.package = sopsInstallSecrets;

  # Environment for the sops-nix systemd user service.
  # %t expands to the runtime directory of the user (usually /run/user/<UID>).
  sops.environment.SSH_AUTH_SOCK = bitwardenSshSocket;
  # Non-blocking background watcher:
  # start sops-nix only after Bitwarden is unlocked and the expected
  # SSH identity is available.
  systemd.user.services.bitwarden-sops-trigger = {
    Unit = {
      Description = "Start sops-nix once Bitwarden SSH agent is unlocked";
      After = [
        "graphical-session.target"
      ];
      PartOf = [
        "graphical-session.target"
      ];
    };

    Service = {
      Type = "simple";
      RemainAfterExit = true;
      Restart = "on-failure";
      RestartSec = "10s";

      ExecStart = "${pkgs.writeShellScript "bitwarden-sops-trigger" ''
        set -euo pipefail

        : "''${XDG_RUNTIME_DIR:?XDG_RUNTIME_DIR is not set}"

        export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/qs-bitwarden-cli/ssh-agent.sock"

        identity_file="${ageIdentityFile}"
        ready_marker="$XDG_RUNTIME_DIR/sops-nix-user-secrets.ready"
        rm -f "$ready_marker"
        expected_fingerprint="SHA256:p8yptFdQAi5MeDAwsjq+xM04/D7aZW3cQk2TTfL6a/w"

        echo "Waiting for Bitwarden SSH agent and identity desktop nix..."

        # Wait for the descriptor, socket and expected identity.
        until [ -s "$identity_file" ] \
          && [ -S "$SSH_AUTH_SOCK" ] \
          && ${pkgs.openssh}/bin/ssh-add -l 2>/dev/null \
            | ${pkgs.gnugrep}/bin/grep --quiet --fixed-strings "$expected_fingerprint"; do
          sleep 2
        done

        echo "Bitwarden identity desktop nix is available; starting sops-nix."

        ready_marker="$XDG_RUNTIME_DIR/sops-nix-user-secrets.ready"
        touch "$ready_marker"
        if ! ${pkgs.systemd}/bin/systemctl --user start sops-nix.service; then
          rm -f "$ready_marker"
          exit 1
        fi
      ''}";
    };

    Install.WantedBy = [
      "graphical-session.target"
    ];
  };

  # Activate XDG autostart entries as part of the NixOS-managed Sway session.
  xdg.configFile."systemd/user/sway-session.target.d/50-xdg-autostart.conf".text = ''
    [Unit]
    Wants=xdg-desktop-autostart.target
  '';
}
