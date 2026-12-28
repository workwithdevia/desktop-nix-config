{
  inputs,
  lib,
  system,
  hostMetadata,
  ...
}:
lib.mkIf hostMetadata.features.winapps {
  environment.systemPackages = [
    inputs.winapps.packages.${system}.winapps
    inputs.winapps.packages.${system}.winapps-launcher
  ];
}
