{lib}: {
  description = "Android Studio, device access and emulator acceleration.";
  options.devServerPorts = lib.mkOption {
    type = lib.types.listOf lib.types.port;
    default = [1420];
    description = "TCP ports opened for development servers.";
  };
  nixos = [./nixos.nix];
}
