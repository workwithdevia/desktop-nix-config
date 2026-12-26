{
  pkgs,
  inputs,
  hostMetadata,
  ...
}: {
  imports = [
    ./hardware-configuration.nix
    inputs.disko.nixosModules.disko
    ./disko/nvme-root.nix
    ./disko/ssd-persist.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  system.stateVersion = "26.11";

  # ============================================================
  # CPU: Intel RAPL power limits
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
  # Intel UHD 630: graphics acceleration and video decoding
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
  # CACHYOS KERNEL: alternative performance profile
  # ============================================================

  nixpkgs.overlays = [
    inputs.nix-cachyos-kernel.overlays.pinned
  ];

  boot.kernelPackages =
    pkgs.cachyosKernels.linuxPackages-cachyos-latest-lto-x86_64-v3;

  # More time to select the kernel in systemd-boot.
  boot.loader.timeout = 8;

  # Automatic distribution of hardware interrupts
  services.irqbalance.enable = true;

  # Desktop memory management with ZRAM + SSD swap
  boot.kernel.sysctl = {
    "vm.swappiness" = 100;
  };

  # ============================================================
  # AGROLAB: working directories on the NVMe
  # ============================================================

  systemd.tmpfiles.rules = let
    owner = hostMetadata.primaryUser;
  in
    map (dir: "d ${dir} 0750 ${owner} users -") [
      "/agrolab"
      "/agrolab/workspaces"
      "/agrolab/cache"
      "/agrolab/tmp"
      "/agrolab/datasets"
      "/agrolab/experiments"
      "/agrolab/assets"
    ];
}
