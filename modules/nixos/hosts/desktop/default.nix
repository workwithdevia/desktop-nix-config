# Host desktop (desktop): punto de entrada de sus módulos.
{
  config,
  inputs,
  pkgs,
  system,
  ...
}: {
  imports = [
    ../../services/gitlab-runner.nix
    /*
    ../../virtualisation/libvirt.nix
    ../../virtualisation/android.nix
    ../../virtualisation/waydroid
    */

    ../../services/droidcam.nix
    ./udev.nix
    ./portal.nix
    ./locale.nix
  ];

  services = {
    droidcam-client.enable = true;
  };

  security.rtkit.enable = true;

  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
  };

  environment.systemPackages = with pkgs; [
    fuzzel
    slurp
    inputs.winapps.packages.${system}.winapps
    inputs.winapps.packages.${system}.winapps-launcher
  ];
}
