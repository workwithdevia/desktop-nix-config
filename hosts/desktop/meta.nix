{
  system = "x86_64-linux";
  stateVersion = "26.11";
  hostAgeRecipient = "age1v3ryu5e0ylwu9qz05s0qwa49u55m7pv4xlmmtgjn092wf782vd7qkt6ynh";
  users = ["workwithdevia"];
  primaryUser = "workwithdevia";
  features = {
    gpuRemote = true;
    gitlabRunner = true;
    realtekALC897 = true;
    droidcam = true;
  };
  network = {
    trustedSubnets = ["192.168.40.0/24"];
    droidcamAddress = "192.168.40.4";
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
