# Intel power limits and energy preference of this machine.
{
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
}
