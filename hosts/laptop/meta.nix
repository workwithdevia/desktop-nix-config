{
  system = "x86_64-linux";
  stateVersion = "26.11";
  hostAgeRecipient = "age174st4jv6hxnf8690pzwpsza0w49ccwl8zap0kg7nxddmsqsl23kseqr4nx";
  users = ["operator"];
  primaryUser = "operator";
  features = {
    gpuRemote = false;
    gitlabRunner = false;
    realtekALC897 = true;
  };
  network.trustedSubnets = ["192.168.40.0/24"];
  role = "laptop";
  desktop = "sway-dux";
  homeTmpfsSize = "4G";
  defaultWorkProfile = "SecurityAudit";
  keyboard = {
    layout = "es"; # compositor and console
    systemLayout = "latam"; # X11/XWayland (services.xserver.xkb)
  };
  displays = {
    comment = "Display settings for laptop";
    outputs = [
      {
        name = "eDP-1";
        width = 1920;
        height = 1080;
        workspaces = [1];
      }
    ];
  };
}
