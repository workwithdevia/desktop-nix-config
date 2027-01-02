# Laptop role: power, language and wireless networking tools.
{pkgs, ...}: {
  imports = [
    ./power.nix
    ./luks-tpm.nix
    ./locale.nix
  ];

  # Intel HD 620 VA-API decoding (iHD); this does not change GPUI rendering.
  hardware.graphics = {
    enable = true;
    extraPackages = with pkgs; [intel-media-driver];
  };
  environment.sessionVariables.LIBVA_DRIVER_NAME = "iHD";

  environment.systemPackages = with pkgs; [
    iw
    wl-clipboard
  ];
}
