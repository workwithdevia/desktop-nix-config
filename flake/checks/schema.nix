# Negative tests: invalid declarations must be rejected.
{
  pkgs,
  lib,
  validate,
  validateUser,
  declarations,
  hostMetadata,
}: let
  readToml = path: builtins.fromTOML (builtins.readFile (declarations + path));

  name = builtins.head (builtins.attrNames hostMetadata);
  raw = readToml "/hosts/${name}/host.toml";
  features = raw.features or {};

  userName = builtins.head hostMetadata.${name}.users;
  user = readToml "/users/${userName}/user.toml";

  hostCases = {
    "unknown key" = raw // {bogusKey = true;};
    "unknown feature" = raw // {features.bogusFeature = true;};
    "no role" = raw // {roles = [];};
    "two form factors" = raw // {roles = ["desktop" "laptop"];};
    "default profile not built" =
      raw
      // {
        profiles = {
          build = ["Design"];
          default = "Development";
        };
      };
    "settings for a disabled feature" =
      raw
      // {
        features = features // {waydroid = false;};
        settings.waydroid.externalInterface = "eth0";
      };
    "invalid setting value" =
      raw
      // {
        features = features // {waydroid = true;};
        settings.waydroid.externalInterface = 1;
      };
  };

  userCases = {
    "unknown user key" = user // {bogusKey = true;};
    "system uid" = user // {uid = 1;};
    "unknown feature secret" = user // {featureSecrets.bogus = [];};
  };

  accepted = check: cases:
    builtins.attrNames (lib.filterAttrs (
        _: value: (builtins.tryEval (builtins.deepSeq (check value) true)).success
      )
      cases);

  failures =
    accepted (validate name) hostCases
    ++ accepted (validateUser userName) userCases;
in
  if failures != []
  then throw "schema accepted invalid input: ${lib.concatStringsSep ", " failures}"
  else
    pkgs.runCommand "schema-validation" {} ''
      touch "$out"
    ''
