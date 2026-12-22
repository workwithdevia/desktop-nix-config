{
  config,
  lib,
  ...
}: let
  allowFirewallDisabled = config.my.security.allowFirewallDisabled;
  passwordAuthentication = config.services.openssh.settings.PasswordAuthentication or false;
in {
  options.my.security.allowFirewallDisabled = lib.mkEnableOption "explicitly allow disabling the NixOS firewall";

  config.assertions = [
    {
      assertion = config.networking.firewall.enable || allowFirewallDisabled;
      message = "networking.firewall.enable is false; set my.security.allowFirewallDisabled = true only for an intentional host exception.";
    }
    {
      assertion = !(config.services.openssh.enable && passwordAuthentication == true);
      message = "OpenSSH password authentication is forbidden; use key-based authentication.";
    }
  ];
}
