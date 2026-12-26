{inputs, ...}: {
  imports = [
    ./hardware-configuration.nix
    inputs.disko.nixosModules.disko
    ./disko/nvme-root.nix
    ./disko/ssd-persist.nix
    ./cpu.nix
    ./graphics.nix
    ./kernel.nix
    ./agrolab.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  system.stateVersion = "26.11";

  # More time to select the kernel in systemd-boot.
  boot.loader.timeout = 8;

  # Automatic distribution of hardware interrupts
  services.irqbalance.enable = true;

  # Desktop memory management with ZRAM + SSD swap
  boot.kernel.sysctl = {
    "vm.swappiness" = 100;
  };
}
