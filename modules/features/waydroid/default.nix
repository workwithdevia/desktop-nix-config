{lib}: {
  description = "Waydroid Android container.";
  options.externalInterface = lib.mkOption {
    type = lib.types.nonEmptyStr;
    default = "enp1s0";
    description = "Uplink interface used for NAT.";
  };
  check = settings: _:
    lib.optional (builtins.match "[A-Za-z0-9_.-]{1,15}" settings.externalInterface == null)
    "settings.waydroid.externalInterface must be a network interface name";
  nixos = [./nixos.nix];
}
