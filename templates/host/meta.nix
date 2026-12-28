{
  system = "x86_64-linux";
  stateVersion = "@stateVersion@";
  users = ["@user@"];
  primaryUser = "@user@";
  features = {};
  network.trustedSubnets = [];
  role = "@role@";
  desktop = "@desktop@";
  homeTmpfsSize = "4G";
  defaultWorkProfile = "Development";
  keyboard.layout = "es";
  # Monitor example:
  # { name = "eDP-1"; width = 1920; height = 1080; workspaces = [1]; }
  displays.outputs = [];
}
