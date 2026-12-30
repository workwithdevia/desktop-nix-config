{lib}: {
  description = "Read-only report of files that persistence does not cover.";
  options.scanPaths = lib.mkOption {
    type = lib.types.listOf (lib.types.strMatching "/[^[:space:]]*");
    default = ["/etc/ssh" "/etc/NetworkManager" "/var/lib/nixos" "/var/lib/bluetooth" "/var/log"];
    description = "System directories scanned in addition to the home directory.";
  };
  nixos = [./nixos.nix];
}
