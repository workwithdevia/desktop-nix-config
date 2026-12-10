# Profile: common — Home Manager shared across all hosts
{
  config,
  pkgs,
  lib,
  ...
}: let
  agePluginSshagent = pkgs.callPackage ../../pkgs/age-plugin-sshagent.nix {};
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

  # Interactive `sops` (edit/create secrets): age-plugin-sshagent identity.
  # The Ed25519 key lives in the Bitwarden SSH agent (SSH_AUTH_SOCK) and never touches disk.
  home.sessionVariables.SOPS_AGE_KEY_FILE = "${config.home.homeDirectory}/.config/sops/age/nix.age-plugin-sshagent.identity";

  # Public age-plugin-sshagent descriptor (fingerprint + salt), shared by all hosts.
  # The SSH private key remains inside the Bitwarden agent; this file is safe to version.
  home.file.".config/sops/age/nix.age-plugin-sshagent.identity".source = ./age/nix.age-plugin-sshagent.identity;

  sops.age = {
    generateKey = false;
    plugins = [agePluginSshagent];
    keyFile = "${config.home.homeDirectory}/.config/sops/age/nix.age-plugin-sshagent.identity";
    sshKeyPaths = lib.mkForce [];
  };

  sops.environment.SSH_AUTH_SOCK = "${config.home.homeDirectory}/.bitwarden-ssh-agent.sock";

  # Exposed for initial gitlab-runner registration (read by root only if not registered yet).
  sops.secrets."gitlab/runner_token" = {};

  # Non-blocking background watcher: starts sops-nix once Bitwarden is unlocked.
  systemd.user.services.bitwarden-sops-trigger = {
    Unit = {
      Description = "Start sops-nix once Bitwarden SSH agent is unlocked";
      After = ["graphical-session.target"];
      PartOf = ["graphical-session.target"];
    };
    Service = {
      Type = "simple";
      Restart = "on-failure";
      RestartSec = "10s";
      ExecStart = "${pkgs.writeShellScript "bitwarden-sops-trigger" ''
        set -euo pipefail
        export SSH_AUTH_SOCK="${config.home.homeDirectory}/.bitwarden-ssh-agent.sock"
        identity_file="${config.home.homeDirectory}/.config/sops/age/nix.age-plugin-sshagent.identity"
        expected_fingerprint="SHA256:p8yptFdQAi5MeDAwsjq+xM04/D7aZW3cQk2TTfL6a/w"
        # Wait for the declarative descriptor and the exact Bitwarden key.
        until [ -s "$identity_file" ] && [ -S "$SSH_AUTH_SOCK" ] && \
          ${pkgs.openssh}/bin/ssh-add -l 2>/dev/null | ${pkgs.gnugrep}/bin/grep --quiet --fixed-strings "$expected_fingerprint"; do
          sleep 2
        done
        echo "Bitwarden identity wwd nix is available; starting sops-nix."
        exec ${pkgs.systemd}/bin/systemctl --user start sops-nix.service
      ''}";
    };
    Install.WantedBy = ["graphical-session.target"];
  };

  # Activate XDG autostart entries as part of the NixOS-managed Sway session.
  xdg.configFile."systemd/user/sway-session.target.d/50-xdg-autostart.conf".text = ''
    [Unit]
    Wants=xdg-desktop-autostart.target
  '';
}
