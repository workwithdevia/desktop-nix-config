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
  home.sessionVariables.SOPS_AGE_KEY_FILE = "${config.home.homeDirectory}/.config/sops/age/sshagent-wwd-nix.txt";

  sops.age = {
    generateKey = false;
    plugins = [agePluginSshagent];
    keyFile = "${config.home.homeDirectory}/.config/sops/age/sshagent-wwd-nix.txt";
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
      ExecStart = "${pkgs.writeShellScript "bitwarden-sops-trigger" ''
        export SSH_AUTH_SOCK="${config.home.homeDirectory}/.bitwarden-ssh-agent.sock"
        until [ -S "$SSH_AUTH_SOCK" ] && ${pkgs.openssh}/bin/ssh-add -L >/dev/null 2>&1; do
          sleep 2
        done
        exec ${pkgs.systemd}/bin/systemctl --user start sops-nix.service
      ''}";
    };
    Install.WantedBy = ["graphical-session.target"];
  };

  # Do not auto-start sops-nix on login; bitwarden-sops-trigger starts it after unlock.
  systemd.user.services.sops-nix.Install.WantedBy = lib.mkForce [];
}
