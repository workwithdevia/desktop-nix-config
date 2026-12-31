# Folder-based discovery: adding a piece requires no wiring in the flake.
# Every manifest is validated here, so a typo fails with the file name.
# extraRoot (a declarations repository) may add features/, roles/ and profiles/.
# It can only add: redefining a core name is an error, never a silent override.
{
  lib,
  extraRoot ? null,
}: let
  dirs = path:
    builtins.attrNames
    (lib.filterAttrs (_: type: type == "directory") (builtins.readDir path));

  # <root>/<name>/default.nix: an attrset, or a function of {lib}.
  manifests = {
    kind,
    allowed,
    required,
    defaults,
  }: let
    coreRoot = ../modules + "/${kind}";
    namesIn = root: lib.remove "common" (dirs root);
    hasExtra = extraRoot != null && builtins.pathExists (extraRoot + "/${kind}");
    coreNames = namesIn coreRoot;
    extraNames = lib.optionals hasExtra (namesIn (extraRoot + "/${kind}"));
    clashes = lib.intersectLists coreNames extraNames;

    load = root: label: name: let
      dir = root + "/${name}";
      raw = import dir;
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
      else defaults // value // {inherit dir;};
  in
    if clashes != []
    then throw "${kind}/: names already defined by the core: ${lib.concatStringsSep ", " clashes}"
    else
      lib.genAttrs coreNames (load coreRoot "modules/${kind}")
      // lib.optionalAttrs hasExtra
      (lib.genAttrs extraNames (load (extraRoot + "/${kind}") kind));

  # { description; options ? {}; nixos ? []; home ? []; check ? (_: _: []); }
  # check receives the typed settings and the host metadata of an enabled
  # feature and returns a list of error messages.
  features = manifests {
    kind = "features";
    allowed = ["description" "options" "nixos" "home" "check"];
    required = ["description"];
    defaults = {
      options = {};
      nixos = [];
      home = [];
      check = _: _: [];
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
    kind = "roles";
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
    kind = "profiles";
    allowed = ["description" "home"];
    required = ["description" "home"];
    defaults = {};
  };

  compositions = dirs ../modules/desktop/compositions;
  desktopCompositors = ["sway" "niri"];
  desktopShells = ["dux" "gpui"];
  # "<compositor>-<shell>" names accepted by hosts/<host>/host.toml.
  environments = lib.listToAttrs (lib.concatMap (compositor:
    map (shell: lib.nameValuePair "${compositor}-${shell}" {inherit compositor shell;})
    desktopShells)
  desktopCompositors);
  workProfiles = builtins.attrNames profiles;
in {
  inherit dirs features roles profiles compositions workProfiles desktopCompositors desktopShells environments;

  # Plain data for scripts and for external declaration repositories.
  catalogue = {
    roles = lib.mapAttrs (_: role: {inherit (role) kind description features;}) roles;
    features = lib.mapAttrs (_: feature: feature.description) features;
    profiles = workProfiles;
    inherit compositions desktopCompositors desktopShells;
    environments = builtins.attrNames environments;
  };

  # Preferences of each component: declared on every host.
  desktopOptions = builtins.filter builtins.pathExists (
    map (name: ../modules/desktop + "/${name}/options.nix") (dirs ../modules/desktop)
  );
}
