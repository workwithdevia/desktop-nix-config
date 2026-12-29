# Folder-based discovery: adding a piece requires no wiring in the flake.
# Every manifest is validated here, so a typo fails with the file name.
{lib}: let
  dirs = path:
    builtins.attrNames
    (lib.filterAttrs (_: type: type == "directory") (builtins.readDir path));

  # <root>/<name>/default.nix: an attrset, or a function of {lib}.
  manifests = {
    root,
    label,
    allowed,
    required,
    defaults,
  }:
    lib.genAttrs (lib.remove "common" (dirs root)) (name: let
      raw = import (root + "/${name}");
      value =
        if builtins.isFunction raw
        then raw {inherit lib;}
        else raw;
      file = "${label}/${name}/default.nix";
      unknown = lib.subtractLists allowed (builtins.attrNames value);
      missing = builtins.filter (key: !(value ? ${key})) required;
    in
      if unknown != []
      then throw "${file}: unknown keys: ${lib.concatStringsSep ", " unknown}"
      else if missing != []
      then throw "${file}: missing keys: ${lib.concatStringsSep ", " missing}"
      else defaults // value);

  # { description; options ? {}; nixos ? []; home ? []; }
  features = manifests {
    root = ../modules/features;
    label = "modules/features";
    allowed = ["description" "options" "nixos" "home"];
    required = ["description"];
    defaults = {
      options = {};
      nixos = [];
      home = [];
    };
  };

  checkRole = name: role: let
    file = "modules/roles/${name}/default.nix";
    unknown = builtins.filter (feature: !(features ? ${feature})) role.features;
  in
    if !(builtins.elem role.kind ["formFactor" "functional"])
    then throw "${file}: kind must be formFactor or functional"
    else if unknown != []
    then throw "${file}: unknown features: ${lib.concatStringsSep ", " unknown}"
    else role;

  # { kind; description; features ? []; nixos ? []; home ? []; }
  roles = lib.mapAttrs checkRole (manifests {
    root = ../modules/roles;
    label = "modules/roles";
    allowed = ["kind" "description" "features" "nixos" "home"];
    required = ["kind" "description"];
    defaults = {
      features = [];
      nixos = [];
      home = [];
    };
  });

  # Work profiles: { description; home; }
  profiles = manifests {
    root = ../modules/profiles;
    label = "modules/profiles";
    allowed = ["description" "home"];
    required = ["description" "home"];
    defaults = {};
  };

  compositions = dirs ../modules/desktop/compositions;
  workProfiles = builtins.attrNames profiles;
in {
  inherit dirs features roles profiles compositions workProfiles;

  # Plain data for scripts and for external declaration repositories.
  catalogue = {
    roles = lib.mapAttrs (_: role: {inherit (role) kind description features;}) roles;
    features = lib.mapAttrs (_: feature: feature.description) features;
    profiles = workProfiles;
    inherit compositions;
  };

  # Preferences of each component: declared on every host.
  desktopOptions = builtins.filter builtins.pathExists (
    map (name: ../modules/desktop + "/${name}/options.nix") (dirs ../modules/desktop)
  );
}
