{
  hostMetadata,
  lib,
  ...
}: let
  inherit (hostMetadata) displays;
in {
  xdg.configFile = {
    "sway/config.d/host-displays".text = ''
      # ${displays.comment}
      ${lib.concatStringsSep "\n" displays.commands}
    '';

    sway = {
      source = lib.fileset.toSource {
        root = ./config;
        fileset = lib.fileset.difference ./config ./config/scripts;
      };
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
