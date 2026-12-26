# Folder-based discovery: adding a piece requires no wiring in the flake.
{lib}: let
  dirs = path:
    builtins.attrNames
    (lib.filterAttrs (_: type: type == "directory") (builtins.readDir path));
in {
  inherit dirs;

  roles = lib.remove "common" (dirs ../modules/roles);
  compositions = dirs ../modules/desktop/compositions;
  workProfiles = builtins.attrNames (import ../modules/roles/common/work-profile-packages.nix);

  # modules/features/<name>/default.nix: { description; nixos ? []; home ? []; }
  features = lib.genAttrs (dirs ../modules/features) (name:
    {
      nixos = [];
      home = [];
    }
    // import (../modules/features + "/${name}"));

  # Preferences of each component: declared on every host.
  desktopOptions = builtins.filter builtins.pathExists (
    map (name: ../modules/desktop + "/${name}/options.nix") (dirs ../modules/desktop)
  );
}
