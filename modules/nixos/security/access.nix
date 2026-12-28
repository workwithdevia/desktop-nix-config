{
  config,
  lib,
  hostMetadata,
  ...
}: let
  cfg = config.my.security;
in {
  options.my.security = {
    enableFail2ban = lib.mkEnableOption "fail2ban SSH protection";
    enableOpenSSH = lib.mkEnableOption "OpenSSH secure server";
  };

  config = {
    services.fail2ban = lib.mkIf cfg.enableFail2ban {
      enable = true;
      bantime = "24h";
      maxretry = 3;
      ignoreIP = hostMetadata.network.trustedSubnets;
    };

    services.openssh = lib.mkIf cfg.enableOpenSSH {
      enable = true;
      settings = {
        PermitRootLogin = "no";
        PasswordAuthentication = false;
      };
    };
  };
}
