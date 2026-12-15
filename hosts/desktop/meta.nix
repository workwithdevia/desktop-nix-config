{
  system = "x86_64-linux";
  stateVersion = "26.11";
  hostAgeRecipient = "age1v3ryu5e0ylwu9qz05s0qwa49u55m7pv4xlmmtgjn092wf782vd7qkt6ynh";
  # El primer usuario es el principal (greeter, /agrolab, checks).
  users = ["workwithdevia"];
  features.gpuRemote = true;
  features.gitlabRunner = false;
  features.realtekALC897 = true;
  role = "desktop";
  homeTmpfsSize = "8G";
  defaultWorkProfile = "Development";
  displays = {
    comment = "Display settings for multi-monitor desktop";
    commands = [
      "output HDMI-A-2 pos 0 0 res 1920x1080"
      "output DP-2 pos 1920 0 res 1920x1080"
      "focus HDMI-A-2"
      "workspace 1 output HDMI-A-2"
      "workspace 2 output DP-2"
    ];
  };
}
