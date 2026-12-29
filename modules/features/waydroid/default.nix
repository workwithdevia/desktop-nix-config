{lib}: {
  description = "Waydroid Android container.";
  options.externalInterface = lib.mkOption {
    type = lib.types.nonEmptyStr;
    default = "enp1s0";
    description = "Uplink interface used for NAT.";
  };
  nixos = [./nixos.nix];
}
