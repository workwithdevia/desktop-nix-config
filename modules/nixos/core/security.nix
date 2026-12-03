{
  pkgs,
  inputs,
  ...
}: {
  # Enable the global firewall.
  networking.firewall.enable = true;

  networking.nftables.enable = true;

  # Polkit is essential for Wayland.
  security.polkit.enable = true;

  #boot.kernelPackages = pkgs.linuxPackages_xanmod_latest;

  powerManagement.cpuFreqGovernor = "performance";

  # Enable fast memory compression in RAM
  zramSwap.enable = true;

  # Tweak kernel parameters for better memory management
  boot.kernel.sysctl = {
    # Keep software in physical RAM longer before swapping
    "vm.swappiness" = 10;

    # Improve filesystem cache management
    "vm.vfs_cache_pressure" = 50;
  };
  boot.kernelPackages = pkgs.linuxPackages_latest;
}
