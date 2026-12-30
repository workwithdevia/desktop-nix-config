# Contract of every feature: documented, disabled by default, typed, and with a
# valid example. invalid.toml lists extra inputs that must be rejected.
{
  pkgs,
  lib,
  validate,
  declarations,
  hostMetadata,
  discover,
}: let
  name = builtins.head (builtins.attrNames hostMetadata);
  raw = builtins.fromTOML (builtins.readFile (declarations + "/hosts/${name}/host.toml"));

  # The laptop role enables no feature, so this host starts with everything off.
  base =
    raw
    // {
      roles = ["laptop"];
      features = {};
      settings = {};
      network = removeAttrs (raw.network or {}) ["droidcamAddress"];
    };

  accepts = input: (builtins.tryEval (builtins.deepSeq (validate name input) true)).success;
  defaults = (validate name base).features;

  checkFeature = feature: manifest: let
    require = condition: message: condition || throw "feature ${feature}: ${message}";
    read = file: builtins.fromTOML (builtins.readFile (manifest.dir + "/${file}"));
    has = file: builtins.pathExists (manifest.dir + "/${file}");
    valid = lib.recursiveUpdate base (read "example.toml");
    over = extra: lib.recursiveUpdate valid extra;
    cases =
      {
        "non-boolean flag" = over {features.${feature} = "yes";};
        "unknown setting" = over {settings.${feature}.bogusSetting = true;};
        "settings while disabled" = lib.recursiveUpdate base {
          features.${feature} = false;
          settings.${feature} = {};
        };
      }
      // lib.optionalAttrs (has "invalid.toml")
      (lib.mapAttrs (_: lib.recursiveUpdate base) (read "invalid.toml").cases);
    wronglyAccepted = builtins.attrNames (lib.filterAttrs (_: accepts) cases);
  in
    require (has "README.md") "README.md is missing"
    && require (has "example.toml") "example.toml is missing"
    && require (!defaults.${feature}) "must be disabled by default"
    && require (manifest.options == {} || has "invalid.toml") "invalid.toml is missing"
    && require (validate name valid).features.${feature} "example.toml does not enable it"
    && require (wronglyAccepted == [])
    "accepted invalid input: ${lib.concatStringsSep ", " wronglyAccepted}";
in
  assert lib.all lib.id (lib.mapAttrsToList checkFeature discover.features);
    pkgs.runCommand "feature-contract" {} ''
      touch "$out"
    ''
