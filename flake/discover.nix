# Descubrimiento por carpetas: añadir una pieza no exige cablearla en el flake.
{lib}: let
  dirs = path:
    builtins.attrNames
    (lib.filterAttrs (_: type: type == "directory") (builtins.readDir path));
in {
  inherit dirs;

  roles = lib.remove "common" (dirs ../modules/roles);
  compositions = dirs ../modules/desktop/compositions;
  workProfiles = builtins.attrNames (import ../modules/roles/common/work-profile-packages.nix);

  # modules/features/<nombre>/default.nix: { description; nixos ? []; home ? []; }
  features = lib.genAttrs (dirs ../modules/features) (name:
    {
      nixos = [];
      home = [];
    }
    // import (../modules/features + "/${name}"));

  # Preferencias de cada componente: se declaran en todos los hosts.
  desktopOptions = builtins.filter builtins.pathExists (
    map (name: ../modules/desktop + "/${name}/options.nix") (dirs ../modules/desktop)
  );
}
