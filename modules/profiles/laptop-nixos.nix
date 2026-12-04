# Profile: laptop-nixos — NixOS extras for pc-portatil (TLP, Bluetooth + GitLab Runner)
{...}: {
  imports = [
    ../nixos/services/gitlab-runner.nix
  ];

  # Power management (laptops only)
  services.tlp = {
    enable = true;
    settings = {
      START_CHARGE_THRESH_BAT0 = 40;
      STOP_CHARGE_THRESH_BAT0 = 80;
    };
  };

  # Bluetooth for mobile peripherals
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = false;
  };

  # GitLab Runner for local CI/CD (tag: pc-portatil)
  services.gitlab-runner-local = {
    enable = true;
    tags = ["pc-portatil" "nixos" "x86_64-linux"];
  };
}
