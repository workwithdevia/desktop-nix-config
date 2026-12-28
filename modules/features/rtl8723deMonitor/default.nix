{lib}: {
  description = "Monitor-mode helper for the RTL8723DE Wi-Fi card.";
  options.interface = lib.mkOption {
    type = lib.types.nonEmptyStr;
    default = "wlp2s0";
  };
  nixos = [./monitor.nix ./enable.nix];
}
