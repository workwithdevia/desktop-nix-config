# Folder-based discovery: adding a piece requires no wiring in the flake.
{lib}: let
  dirs = path:
    builtins.attrNames
    (lib.filterAttrs (_: type: type == "directory") (builtins.readDir path));
in {
  inherit dirs;

  # modules/roles/<name>/default.nix: { kind; description; features; nixos; home; }
  roles = lib.genAttrs (lib.remove "common" (dirs ../modules/roles)) (name:
    {
      features = [];
      nixos = [];
      home = [];
    }
    // import (../modules/roles + "/${name}"));

  compositions = dirs ../modules/desktop/compositions;
  workProfiles = builtins.attrNames (import ../modules/roles/common/work-profile-packages.nix);

  # modules/features/<name>/default.nix (attrset, or function of {lib}):
  #   { description; options ? {}; nixos ? []; home ? []; }
  features = lib.genAttrs (dirs ../modules/features) (name: let
    raw = import (../modules/features + "/${name}");
    feature =
      if builtins.isFunction raw
      then raw {inherit lib;}
      else raw;
  in
    {
      nixos = [];
      home = [];
      options = {};
    }
    // feature);

  # Preferences of each component: declared on every host.
  desktopOptions = builtins.filter builtins.pathExists (
    map (name: ../modules/desktop + "/${name}/options.nix") (dirs ../modules/desktop)
  );
}
