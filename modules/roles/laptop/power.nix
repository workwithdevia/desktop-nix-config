# Laptop: power, thermals, disk and Bluetooth.
{
  pkgs,
  lib,
  ...
}: {
  # Reduce the systemd-boot wait.
  boot.loader.timeout = lib.mkDefault 3;

  # SSD Ext4: avoid atime writes.
  fileSystems."/".options = ["noatime"];

  # Preventive thermal management for Intel.
  services.thermald.enable = true;
  services.power-profiles-daemon.enable = true;
  services.upower.enable = true;

  # Intel HWP Dynamic Boost.
  # Temporarily improves the response of tasks that
  # run again after waiting for I/O operations.
  systemd.services.intel-hwp-dynamic-boost = {
    description = "Intel HWP Dynamic Boost";

    after = ["systemd-modules-load.service"];
    wantedBy = ["multi-user.target"];

    unitConfig.ConditionPathExists = "/sys/devices/system/cpu/intel_pstate/hwp_dynamic_boost";

    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;

      ExecStart = pkgs.writeShellScript "intel-hwp-dynamic-boost" ''
        set -euo pipefail

        NODE="/sys/devices/system/cpu/intel_pstate/hwp_dynamic_boost"

        if [ ! -w "$NODE" ]; then
          echo "HWP Dynamic Boost is not writable."
          exit 1
        fi

        printf '1\n' > "$NODE"

        VALUE="$(${pkgs.coreutils}/bin/cat "$NODE")"

        if [ "$VALUE" != "1" ]; then
          echo "Could not enable HWP Dynamic Boost."
          exit 1
        fi

        echo "Intel HWP Dynamic Boost enabled: $VALUE"
      '';
    };
  };

  # Bluetooth for mobile peripherals
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = false;
  };
}
