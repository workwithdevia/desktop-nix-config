# Negative tests: invalid declarations must be rejected.
{
  pkgs,
  lib,
  validate,
  declarations,
  hostMetadata,
}: let
  name = builtins.head (builtins.attrNames hostMetadata);
  raw = builtins.fromTOML (builtins.readFile (declarations + "/hosts/${name}/host.toml"));
  cases = {
    "unknown key" = raw // {bogusKey = true;};
    "unknown feature" = raw // {features.bogusFeature = true;};
    "two form factors" = raw // {roles = ["desktop" "laptop"];};
    "default profile not built" =
      raw
      // {
        profiles = {
          build = ["Design"];
          default = "Development";
        };
      };
  };
  accepted = builtins.attrNames (lib.filterAttrs (
      _: value: (builtins.tryEval (builtins.deepSeq (validate name value) true)).success
    )
    cases);
in
  if accepted != []
  then throw "schema accepted invalid input: ${lib.concatStringsSep ", " accepted}"
  else
    pkgs.runCommand "schema-validation" {} ''
      touch "$out"
    ''
