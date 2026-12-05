{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: {
  imports = [
    ./hardware-configuration.nix
    ../../modules/profiles/common-nixos.nix
    ../../modules/profiles/work-modes.nix
    ../../modules/profiles/desktop-nixos.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = "pc-wwd";
  system.stateVersion = "26.11";

  # ============================================================
  # CPU: límites de potencia Intel RAPL
  # ============================================================

  systemd.services.cpu-power-limit = {
    description = "Apply Intel CPU power limits";

    wantedBy = ["multi-user.target"];
    after = ["systemd-modules-load.service"];

    unitConfig.ConditionPathExists = "/sys/class/powercap/intel-rapl:0";

    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };

    script = ''
      set -eu

      RAPL="/sys/class/powercap/intel-rapl:0"

      for limit_file in "$RAPL"/constraint_*_power_limit_uw; do
        [ -e "$limit_file" ] || continue
        [ -w "$limit_file" ] || continue

        name_file="''${limit_file%_power_limit_uw}_name"
        [ -r "$name_file" ] || continue

        name="$(cat "$name_file")"

        case "$name" in
          *long*|*sustained*)
            value=55000000
            ;;
          *short*|*burst*)
            value=70000000
            ;;
          *)
            continue
            ;;
        esac

        printf '%s\n' "$value" > "$limit_file"
        echo "Applied $name: $value microwatts"
      done
    '';
  };

  # ============================================================
  # Intel UHD 630: aceleración gráfica y decodificación de vídeo
  # ============================================================

  hardware.graphics = {
    enable = true;

    extraPackages = with pkgs; [
      intel-media-driver
    ];
  };

  environment.sessionVariables = {
    LIBVA_DRIVER_NAME = "iHD";
  };

  # ============================================================
  # Nix: optimización periódica del store
  # ============================================================

  nix.optimise = {
    automatic = true;
    dates = ["Sun 04:00"];
  };

  # ============================================================
  # INTEL HWP / SPEED SHIFT
  # ============================================================

  systemd.services.cpu-epp = {
    description = "Configure Intel HWP Energy Performance Preference";

    wantedBy = ["multi-user.target"];

    requires = [
      "cpufreq.service"
      "cpu-power-limit.service"
    ];

    after = [
      "cpufreq.service"
      "cpu-power-limit.service"
    ];

    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };

    script = ''
      set -eu

      FOUND=0

      for policy in /sys/devices/system/cpu/cpufreq/policy*; do
        [ -d "$policy" ] || continue

        EPP="$policy/energy_performance_preference"

        [ -w "$EPP" ] || continue

        printf '%s\n' balance_performance > "$EPP"

        FOUND=1
      done

      if [ "$FOUND" -ne 1 ]; then
        echo "No writable HWP EPP policies found" >&2
        exit 1
      fi
    '';
  };

  # ============================================================
  # CACHYOS KERNEL: perfil alternativo de rendimiento
  # ============================================================

  nixpkgs.overlays = [
    inputs.nix-cachyos-kernel.overlays.pinned
  ];

  boot.kernelPackages =
    pkgs.cachyosKernels.linuxPackages-cachyos-latest-lto-x86_64-v3;

  # Más tiempo para seleccionar el kernel en systemd-boot.
  boot.loader.timeout = 8;

  # Distribución automática de interrupciones de hardware
  services.irqbalance.enable = true;

  # Gestión de memoria para escritorio con ZRAM + swap SSD
  boot.kernel.sysctl = {
    "vm.swappiness" = 100;
  };

  # ============================================================
  # AGROLAB: directorios de trabajo en el NVMe
  # ============================================================

  systemd.tmpfiles.rules = [
    "d /agrolab 0750 workwithdevia users -"
    "d /agrolab/workspaces 0750 workwithdevia users -"
    "d /agrolab/cache 0750 workwithdevia users -"
    "d /agrolab/tmp 0750 workwithdevia users -"
    "d /agrolab/datasets 0750 workwithdevia users -"
    "d /agrolab/experiments 0750 workwithdevia users -"
    "d /agrolab/assets 0750 workwithdevia users -"
  ];
}
