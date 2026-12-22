# Rol desktop: solo lo propio de la forma física. El escritorio lo aporta la composición.
{
  inputs,
  pkgs,
  system,
  ...
}: {
  imports = [
    ../common/nixos.nix
    ../common/work-modes.nix
    ../../nixos/services/droidcam.nix
    ./udev.nix
    ./locale.nix
  ];

  services.droidcam-client.enable = true;

  security.rtkit.enable = true;

  environment.systemPackages = with pkgs; [
    fuzzel
    slurp
    inputs.winapps.packages.${system}.winapps
    inputs.winapps.packages.${system}.winapps-launcher
  ];
}
