{
  config,
  pkgs,
  ...
}: {
  # Add the user to the groups required for mobile development.
  # 'adbusers': allows USB connection and debugging with physical devices.
  # 'kvm': enables hardware acceleration for the Android emulator.
  users.users.workwithdevia = {
    extraGroups = [
      "adbusers"
      "kvm"
    ];
  };

  # Install Android Studio system-wide (includes the FHS environment).
  environment.systemPackages = with pkgs; [
    android-studio
    android-tools
  ];

  networking.firewall = {
    enable = true;
    allowedTCPPorts = [
      1420
    ];
  };
}
