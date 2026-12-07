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

  # `sops` interactivo (editar/crear secretos): identidad del plugin age-plugin-sshagent.
  # La clave Ed25519 vive en el agente de Bitwarden (SSH_AUTH_SOCK) y no toca el disco.
  home.sessionVariables.SOPS_AGE_KEY_FILE = "${config.home.homeDirectory}/.config/sops/age/sshagent-wwd-nix.txt";

  sops.age = {
    plugins = [agePluginSshagent];

    keyFile = "${config.home.homeDirectory}/.config/sops/age/sshagent-wwd-nix.txt";

    sshKeyPaths = lib.mkForce [];
  };

  sops.environment.SSH_AUTH_SOCK = "${config.home.homeDirectory}/.bitwarden-ssh-agent.sock";

  wayland.windowManager.sway.config.input = {
    "type:keyboard" = {
      xkb_layout = "latam"; # Match this to your keyboard layout (latam or us).
      xkb_options = "caps:super";
    };
  };
}
