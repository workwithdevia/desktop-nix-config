# Provider API keys: only those the user declares for gpuRemote hosts.
{
  config,
  lib,
  ...
}: let
  granted = config.my.user.featureSecrets.gpuRemote or [];
in {
  sops.secrets = lib.mkMerge [
    (lib.mkIf config.my.security.runpodReadOnlyApi.enable {
      "runpod-api-key".mode = "0400";
    })
    (lib.mkIf config.my.security.saladReadOnlyApi.enable {
      "salad-api-key".mode = "0400";
    })
  ];
  my.security.runpodReadOnlyApi.enable = lib.mkDefault (builtins.elem "runpod-api-key" granted);
  my.security.saladReadOnlyApi.enable = lib.mkDefault (builtins.elem "salad-api-key" granted);
}
