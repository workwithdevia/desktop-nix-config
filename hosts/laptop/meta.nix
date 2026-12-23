{
  system = "x86_64-linux";
  stateVersion = "26.11";
  hostAgeRecipient = "age174st4jv6hxnf8690pzwpsza0w49ccwl8zap0kg7nxddmsqsl23kseqr4nx";
  # El primer usuario es el principal (greeter, /agrolab, checks).
  users = ["operator"];
  features = {
    gpuRemote = false;
    gitlabRunner = false;
    realtekALC897 = true;
  };
  role = "laptop";
  desktop = "sway-dux";
  homeTmpfsSize = "4G";
  defaultWorkProfile = "SecurityAudit";
  keyboard = {
    layout = "es"; # compositor y consola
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
