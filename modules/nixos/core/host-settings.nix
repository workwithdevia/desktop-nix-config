# Plain host settings taken from host.toml.
{
  hostMetadata,
  lib,
  ...
}: let
  loader = hostMetadata.boot;
  inherit (hostMetadata) tuning;
in {
  system = {inherit (hostMetadata) stateVersion;};

  time.timeZone = hostMetadata.timeZone;

  boot.loader = {
    systemd-boot.enable = lib.mkIf loader.systemdBoot true;
    efi.canTouchEfiVariables = lib.mkIf loader.systemdBoot true;
    timeout = lib.mkIf (loader.timeout != null) loader.timeout;
  };

  boot.kernel.sysctl = lib.mkIf (tuning.swappiness != null) {
    "vm.swappiness" = tuning.swappiness;
  };
}
