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

  systemd.user.services.wait-bitwarden-ssh-agent = {
    Unit = {
      Description = "Wait for Bitwarden SSH agent to be unlocked";
      After = ["graphical-session.target"];
      PartOf = ["graphical-session.target"];
    };
    Service = {
      Type = "oneshot";
      RemainAfterExit = true;
      TimeoutStartSec = 0;
      ExecStart = "${pkgs.writeShellScript "wait-bitwarden-ssh-agent" ''
        export SSH_AUTH_SOCK="${config.home.homeDirectory}/.bitwarden-ssh-agent.sock"
        until [ -S "$SSH_AUTH_SOCK" ] && ${pkgs.openssh}/bin/ssh-add -L >/dev/null 2>&1; do
          sleep 2
        done
      ''}";
    };
    Install.WantedBy = ["graphical-session.target"];
  };

  systemd.user.services.sops-nix = {
    Unit = {
      After = ["wait-bitwarden-ssh-agent.service"];
      Requires = ["wait-bitwarden-ssh-agent.service"];
    };
    Install.WantedBy = lib.mkForce ["graphical-session.target"];
  };
}
