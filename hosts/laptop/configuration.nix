{inputs, ...}: {
  imports = [
    inputs.disko.nixosModules.disko
    ./disko/sda-root.nix
    ./hardware-configuration.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  my.wifiMonitor = {
    enable = true;
    interface = "wlp2s0";
  };

  system.stateVersion = "26.11";
}
