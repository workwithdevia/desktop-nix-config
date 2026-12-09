{
  hostMetadata,
  lib,
  ...
}: let
  inherit (hostMetadata) displays;
in {
  imports = [
    ./screen-recording.nix
  ];

  xdg.configFile = {
    "sway/config.d/host-displays".text = ''
      # ${displays.comment}
      ${lib.concatStringsSep "\n" displays.commands}
    '';

    sway = {
      source = ./config;
      recursive = true;
    };

    # Make all files inside ~/.config/sway/scripts executable
    "sway/scripts" = {
      source = ./config/scripts;
      recursive = true;
      executable = true;
    };
  };
}
