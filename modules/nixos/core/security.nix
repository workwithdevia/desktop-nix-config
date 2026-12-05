{
  pkgs,
  inputs,
  lib,
  ...
}: {
  # Enable the global firewall.
  networking.firewall.enable = true;

  networking.nftables.enable = true;

  # Polkit is essential for Wayland.
  security.polkit.enable = true;

  #boot.kernelPackages = pkgs.linuxPackages_xanmod_latest;

  powerManagement.cpuFreqGovernor = "powersave";

  # Enable fast memory compression in RAM
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50;
    priority = 5;
  };

  # Tweak kernel parameters for better memory management
  boot.kernel.sysctl = {
    # Keep software in physical RAM longer before swapping
    "vm.swappiness" = lib.mkDefault 10;
    "vm.page-cluster" = 0;

    # Improve filesystem cache management
    "vm.vfs_cache_pressure" = 50;
  };
  boot.kernelPackages = lib.mkDefault pkgs.linuxPackages_latest;
}
