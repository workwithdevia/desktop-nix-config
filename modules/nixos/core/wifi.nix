{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.my.wifiMonitor;

  interface = lib.escapeShellArg cfg.interface;
  stateFile = "/run/rtl8723de-monitor.state";

  restoreManaged = pkgs.writeShellScript "rtl8723de-restore-managed" ''
    set +e

    IFACE=${interface}
    STATE=${lib.escapeShellArg stateFile}

    IW=${pkgs.iw}/bin/iw
    IP=${pkgs.iproute2}/bin/ip
    NMCLI=${pkgs.networkmanager}/bin/nmcli
    RM=${pkgs.coreutils}/bin/rm
    SLEEP=${pkgs.coreutils}/bin/sleep

    echo "Restaurando $IFACE a managed..."

    if [ ! -e "/sys/class/net/$IFACE" ]; then
      "$RM" -f "$STATE"
      exit 0
    fi

    "$IP" link set "$IFACE" down || true
    "$IW" dev "$IFACE" set type managed || true
    "$IP" link set "$IFACE" up || true

    "$NMCLI" device set "$IFACE" managed yes || true

    "$SLEEP" 1

    PROFILE="--"

    if [ -s "$STATE" ]; then
      IFS= read -r PROFILE < "$STATE" || true
    fi

    if [ -n "$PROFILE" ] && [ "$PROFILE" != "--" ]; then
      "$NMCLI" connection up "$PROFILE" ifname "$IFACE" ||
        "$NMCLI" device connect "$IFACE" || true
    else
      "$NMCLI" device connect "$IFACE" || true
    fi

    "$RM" -f "$STATE"

    echo "Restauracion finalizada."
  '';

  enableMonitor = pkgs.writeShellScript "rtl8723de-enable-monitor" ''
    set -Eeuo pipefail

    IFACE=${interface}
    STATE=${lib.escapeShellArg stateFile}

    IW=${pkgs.iw}/bin/iw
    IP=${pkgs.iproute2}/bin/ip
    NMCLI=${pkgs.networkmanager}/bin/nmcli
    READLINK=${pkgs.coreutils}/bin/readlink
    HEAD=${pkgs.coreutils}/bin/head
    AWK=${pkgs.gawk}/bin/awk
    RESTORE=${restoreManaged}

    echo "Comprobando interfaz..."

    if [ ! -e "/sys/class/net/$IFACE" ]; then
      echo "ERROR: Interfaz $IFACE inexistente."
      exit 1
    fi

    DRIVER="$("$READLINK" -f \
      "/sys/class/net/$IFACE/device/driver" || true)"

    case "$DRIVER" in
      */rtw88_8723de)
        echo "RTL8723DE detectada."
        ;;
      *)
        echo "ERROR: Controlador inesperado: $DRIVER"
        exit 1
        ;;
    esac

    CURRENT="$("$IW" dev "$IFACE" info |
      "$AWK" '$1 == "type" {print $2; exit}')"

    if [ "$CURRENT" = "monitor" ]; then
      echo "La interfaz ya esta en monitor."
      exit 0
    fi

    PROFILE="$("$NMCLI" -g GENERAL.CONNECTION \
      device show "$IFACE" 2>/dev/null |
      "$HEAD" -n 1 || true)"

    if [ -z "$PROFILE" ]; then
      PROFILE="--"
    fi

    umask 077
    printf '%s\n' "$PROFILE" > "$STATE"

    restore_on_failure() {
      STATUS=$?
      trap - EXIT

      if [ "$STATUS" -ne 0 ]; then
        echo "Fallo detectado. Restaurando Wi-Fi..."
        "$RESTORE" || true
      fi

      exit "$STATUS"
    }

    trap restore_on_failure EXIT

    echo "Desconectando NetworkManager..."
    "$NMCLI" device disconnect "$IFACE" || true
    "$NMCLI" device set "$IFACE" managed no

    "$IP" link set "$IFACE" down

    echo "Activando modo monitor..."
    "$IW" dev "$IFACE" set type monitor

    "$IP" link set "$IFACE" up

    CURRENT="$("$IW" dev "$IFACE" info |
      "$AWK" '$1 == "type" {print $2; exit}')"

    if [ "$CURRENT" != "monitor" ]; then
      echo "ERROR: No se pudo verificar el modo monitor."
      exit 1
    fi

    trap - EXIT

    echo "MONITOR ACTIVADO CORRECTAMENTE."
    "$IW" dev "$IFACE" info
  '';
in {
  options.my.wifiMonitor = {
    enable = lib.mkEnableOption "RTL8723DE wireless monitor mode";

    interface = lib.mkOption {
      type = lib.types.str;
      default = "wlp2s0";
      description = "Wireless interface used for monitor mode.";
    };
  };

  config = lib.mkMerge [
    {
      networking.networkmanager.enable = true;
      hardware.enableRedistributableFirmware = true;
    }

    (lib.mkIf cfg.enable {
      systemd.services.rtl8723de-monitor = {
        description = "RTL8723DE Wireless Monitor Mode";

        after = ["NetworkManager.service"];
        wants = ["NetworkManager.service"];

        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;

          ExecStart = enableMonitor;
          ExecStop = restoreManaged;

          TimeoutStartSec = "30s";
          TimeoutStopSec = "30s";
        };
      };
    })
  ];
}
