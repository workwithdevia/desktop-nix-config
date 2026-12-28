{
  lib,
  hostMetadata,
  ...
}:
lib.mkIf hostMetadata.features.irqbalance {
  services.irqbalance.enable = true;
}
