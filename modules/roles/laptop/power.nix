# Laptop: energía, térmica, disco y Bluetooth.
{pkgs, ...}: {
  # Reducir espera de systemd-boot.
  boot.loader.timeout = 3;

  # SSD Ext4: evitar escrituras de atime.
  fileSystems."/".options = ["noatime"];

  # Gestion termica preventiva para Intel.
  services.thermald.enable = true;
  services.power-profiles-daemon.enable = true;
  services.upower.enable = true;

  # Intel HWP Dynamic Boost.
  # Mejora temporalmente la respuesta de tareas que
  # vuelven a ejecutarse despues de esperar operaciones de E/S.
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
          echo "HWP Dynamic Boost no es escribible."
          exit 1
        fi

        printf '1\n' > "$NODE"

        VALUE="$(${pkgs.coreutils}/bin/cat "$NODE")"

        if [ "$VALUE" != "1" ]; then
          echo "No se pudo activar HWP Dynamic Boost."
          exit 1
        fi

        echo "Intel HWP Dynamic Boost activado: $VALUE"
      '';
    };
  };

  # Bluetooth for mobile peripherals
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = false;
  };
}
