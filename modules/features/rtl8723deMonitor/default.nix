{lib}: {
  description = "Monitor-mode helper for the RTL8723DE Wi-Fi card.";
  options.interface = lib.mkOption {
    type = lib.types.nonEmptyStr;
    default = "wlp2s0";
  };
  check = settings: _:
    lib.optional (builtins.match "[A-Za-z0-9_.-]{1,15}" settings.interface == null)
    "settings.rtl8723deMonitor.interface must be a network interface name";
  nixos = [./monitor.nix ./enable.nix];
}
