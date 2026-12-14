{
  config,
  lib,
  ...
}: let
  cfg = config.my.security;
in {
  options.my.security.enableFirewallStrict = lib.mkEnableOption "strict firewall rules";

  config = {
    networking.firewall = lib.mkIf cfg.enableFirewallStrict {
      enable = true;
      allowedTCPPorts = [22];
      allowedUDPPorts = [];
      allowPing = false;
      logReversePathDrops = true;
    };
  };
}
