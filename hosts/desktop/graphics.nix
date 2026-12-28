{pkgs, ...}: {
  # ============================================================
  # Intel UHD 630: graphics acceleration and video decoding
  # ============================================================

  hardware.graphics = {
    enable = true;

    extraPackages = with pkgs; [
      intel-media-driver
    ];
  };

  environment.sessionVariables = {
    LIBVA_DRIVER_NAME = "iHD";
  };
}
