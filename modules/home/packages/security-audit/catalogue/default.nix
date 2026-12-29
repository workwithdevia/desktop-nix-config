# Tool catalogue (data only): one file per group, discovered automatically.
pkgs: {
  groups = builtins.listToAttrs (map (file: {
    name = pkgs.lib.removeSuffix ".nix" file;
    value = import (./groups + "/${file}") pkgs;
  }) (builtins.attrNames (builtins.readDir ./groups)));

  heavy = import ./heavy.nix pkgs;
}
