{
  system = "x86_64-linux";
  stateVersion = "@stateVersion@";
  # El primer usuario es el principal.
  users = ["@user@"];
  features = {};
  role = "@role@";
  desktop = "@desktop@";
  homeTmpfsSize = "4G";
  defaultWorkProfile = "Development";
  keyboard.layout = "es";
  # Ejemplo de monitor:
  # { name = "eDP-1"; width = 1920; height = 1080; workspaces = [1]; }
  displays.outputs = [];
}
