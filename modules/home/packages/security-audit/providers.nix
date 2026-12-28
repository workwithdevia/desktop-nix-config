# Provider API keys, only when the gpuRemote feature is on.
{
  config,
  hostMetadata,
  lib,
  ...
}: {
  sops.secrets = lib.mkMerge [
    (lib.mkIf config.my.security.runpodReadOnlyApi.enable {
      "runpod-api-key".mode = "0400";
    })
    (lib.mkIf config.my.security.saladReadOnlyApi.enable {
      "salad-api-key".mode = "0400";
    })
  ];
  my.security.runpodReadOnlyApi.enable = lib.mkDefault (hostMetadata.features.gpuRemote or false);
  my.security.saladReadOnlyApi.enable = lib.mkDefault (hostMetadata.features.gpuRemote or false);
}
