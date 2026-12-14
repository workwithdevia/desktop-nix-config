# Host desktop (pc-wwd): punto de entrada de sus módulos.
{
  config,
  inputs,
  pkgs,
  system,
  ...
}: {
  imports = [
    /*
    ../../virtualisation/libvirt.nix
    ../../virtualisation/android.nix
    ../../virtualisation/waydroid
    */
    ../../services/gitlab-runner.nix
    ../../services/droidcam.nix
    ./udev.nix
    ./portal.nix
    ./locale.nix
  ];

  services = {
    gitlab-runner-local = {
      enable = true;
      tags = [config.networking.hostName "nixos" "x86_64-linux"];
    };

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
