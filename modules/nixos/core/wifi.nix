{
  config,
  pkgs,
  ...
}: {
  # Enable NetworkManager for network management (Wi-Fi and Ethernet).
  networking.networkmanager.enable = true;

  # Ensure firmware support for common wireless cards (Intel, Realtek, etc.).
  hardware.enableRedistributableFirmware = true;
}
