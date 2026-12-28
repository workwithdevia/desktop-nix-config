{
  config,
  lib,
  pkgs,
  ...
}: let
  # Set to true to include tools with large closures.
  withHeavyTools = true;
  c2Frameworks = [];

  keyPath = enabled: name: disabled:
    if enabled
    then config.sops.secrets.${name}.path
    else disabled;

  gpuRemote = pkgs.callPackage ./gpu-remote/package.nix {
    apiKeyPath = keyPath config.my.security.runpodReadOnlyApi.enable "runpod-api-key" "/run/runpod-api-disabled";
    saladApiKeyPath = keyPath config.my.security.saladReadOnlyApi.enable "salad-api-key" "/run/salad-api-disabled";
  };

  inherit (import ./catalogue.nix pkgs) groups heavy;
in {
  home.packages = lib.unique (
    lib.concatLists (lib.attrValues groups)
    ++ lib.optionals withHeavyTools heavy
    ++ lib.optionals config.my.security.enableC2Frameworks c2Frameworks
    ++ [gpuRemote]
  );
}
