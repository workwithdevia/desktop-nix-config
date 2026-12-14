{
  system = "x86_64-linux";
  stateVersion = "26.11";
  # El primer usuario es el principal (greeter, /agrolab, checks).
  users = ["operator"];
  features.gpuRemote = false;
  features.gitlabRunner = false;
  features.realtekALC897 = true;
  role = "laptop";
  homeTmpfsSize = "4G";
  defaultWorkProfile = "SecurityAudit";
  displays = {
    comment = "Display settings for laptop";
    commands = [
      "output eDP-1 pos 0 0 res 1920x1080"
      "workspace 1 output eDP-1"
    ];
  };
}
