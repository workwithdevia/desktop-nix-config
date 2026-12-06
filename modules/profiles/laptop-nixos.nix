# Profile: laptop-nixos — NixOS extras for pc-portatil (TLP, Bluetooth + GitLab Runner)
{pkgs, ...}: {
  imports = [
    ../nixos/services/gitlab-runner.nix
  ];

  my.wifiMonitor = {
    enable = true;
    interface = "wlp2s0";
  };

  # Reducir espera de systemd-boot.
  boot.loader.timeout = 3;

  # SSD Ext4: evitar escrituras de atime.
  fileSystems."/".options = ["noatime"];

  # Gestion termica preventiva para Intel.
  services.thermald.enable = true;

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

  # GitLab Runner for local CI/CD (tag: pc-portatil)
  services.gitlab-runner-local = {
    enable = true;
    tags = ["pc-portatil" "nixos" "x86_64-linux"];
  };

  services.power-profiles-daemon.enable = true;
  services.upower.enable = true;

  services.xserver.xkb = {
    layout = "latam";
    variant = "";
  };

  i18n.defaultLocale = "es_CO.UTF-8";

  i18n.supportedLocales = [
    "es_CO.UTF-8/UTF-8"
    "es_ES.UTF-8/UTF-8"
    "en_US.UTF-8/UTF-8"
  ];

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "es_CO.UTF-8";
    LC_IDENTIFICATION = "es_CO.UTF-8";
    LC_MEASUREMENT = "es_CO.UTF-8";
    LC_MONETARY = "es_CO.UTF-8";
    LC_NAME = "es_CO.UTF-8";
    LC_NUMERIC = "es_CO.UTF-8";
    LC_PAPER = "es_CO.UTF-8";
    LC_TELEPHONE = "es_CO.UTF-8";
    LC_TIME = "es_CO.UTF-8";
  };

  environment.sessionVariables = {
    LANG = "es_CO.UTF-8";
    LC_ALL = "es_CO.UTF-8";
    LC_MESSAGES = "es_CO.UTF-8";
    LANGUAGE = "es_CO:es_ES:es";
  };

  documentation.man.enable = true;
  environment.systemPackages = with pkgs; [
    glibcLocales
    man-pages
    iw
    wl-clipboard
  ];
}
