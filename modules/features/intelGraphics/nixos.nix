{
  pkgs,
  lib,
  hostMetadata,
  ...
}:
lib.mkIf hostMetadata.features.intelGraphics {
  hardware.graphics = {
    enable = true;
    extraPackages = [pkgs.intel-media-driver];
  };

  environment.sessionVariables.LIBVA_DRIVER_NAME = "iHD";
}
