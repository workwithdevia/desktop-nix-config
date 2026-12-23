{
  system = "x86_64-linux";
  stateVersion = "26.11";
  hostAgeRecipient = "age1v3ryu5e0ylwu9qz05s0qwa49u55m7pv4xlmmtgjn092wf782vd7qkt6ynh";
  # El primer usuario es el principal (greeter, /agrolab, checks).
  users = ["workwithdevia"];
  features = {
    gpuRemote = true;
    gitlabRunner = true;
    realtekALC897 = true;
  };
  role = "desktop";
  desktop = "sway-dux";
  homeTmpfsSize = "8G";
  defaultWorkProfile = "Development";
  keyboard.layout = "es";
  displays = {
    comment = "Display settings for multi-monitor desktop";
    mirror = {
      source = "DP-2";
      target = "HDMI-A-2";
    };
    outputs = [
      {
        name = "HDMI-A-2";
        width = 1920;
        height = 1080;
        focus = true;
        workspaces = [1];
      }
      {
        name = "DP-2";
        width = 1920;
        height = 1080;
        x = 1920;
        workspaces = [2];
      }
    ];
  };
}
