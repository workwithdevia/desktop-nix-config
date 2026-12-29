{
  lib,
  hostMetadata,
  ...
}: let
  enabled = hostMetadata.features.exampleFeature;
  inherit (hostMetadata.settings.exampleFeature) dataDirectory;
  validDataDirectory = import ./validation.nix {inherit lib;};
in {
  config = lib.mkIf enabled {
    assertions = [
      {
        assertion = validDataDirectory dataDirectory;
        message = "features.exampleFeature requires settings.exampleFeature.dataDirectory to be a safe absolute path without root, duplicate separators, or parent-directory components.";
      }
    ];

    systemd.tmpfiles.rules = [
      "d ${dataDirectory} 0750 root root -"
    ];
  };
}
