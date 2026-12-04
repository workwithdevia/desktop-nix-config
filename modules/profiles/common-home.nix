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

  home.packages = [agePluginSshagent];

  sops.age.plugins = [agePluginSshagent];

  wayland.windowManager.sway.config.input = {
    "type:keyboard" = {
      xkb_layout = "latam"; # Match this to your keyboard layout (latam or us).
      xkb_options = "caps:super";
    };
  };

  # Same key source as the NixOS layer (hosts/<host>/secrets.yaml):
  # The private key is derived from the ed25519 host key via ssh-to-age.
  sops.age.sshKeyPaths = ["/etc/ssh/ssh_host_ed25519_key"];
}
