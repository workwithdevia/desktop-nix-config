# Profile: common — Home Manager shared across all hosts
{
  config,
  pkgs,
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

  sops.age.plugins = [agePluginSshagent];

  wayland.windowManager.sway.config.input = {
    "type:keyboard" = {
      xkb_layout = "latam"; # Match this to your keyboard layout (latam or us).
      xkb_options = "caps:super";
    };
  };

  # Activación de secretos al login: clave del host (no depende de Bitwarden).
  # The private key is derived from the ed25519 host key via ssh-to-age.
  sops.age.sshKeyPaths = ["/etc/ssh/ssh_host_ed25519_key"];
}
