{
  lib,
  hostMetadata,
  ...
}:
lib.mkIf hostMetadata.features.rtl8723deMonitor {
  my.wifiMonitor = {
    enable = true;
    inherit (hostMetadata.settings.rtl8723deMonitor) interface;
  };
}
