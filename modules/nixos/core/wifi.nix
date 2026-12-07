{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.my.wifiMonitor;

  interface = lib.escapeShellArg cfg.interface;
  stateFile = "/run/rtl8723de-monitor.state";
  fixedChannel =
    if cfg.channel == null
    then ""
    else toString cfg.channel;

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
    FIXED_CHANNEL=${lib.escapeShellArg fixedChannel}

    IW=${pkgs.iw}/bin/iw
    IP=${pkgs.iproute2}/bin/ip
    NMCLI=${pkgs.networkmanager}/bin/nmcli
    READLINK=${pkgs.coreutils}/bin/readlink
    HEAD=${pkgs.coreutils}/bin/head
    AWK=${pkgs.gawk}/bin/awk
    GREP=${pkgs.gnugrep}/bin/grep
    RESTORE=${restoreManaged}

    echo "Comprobando interfaz..."

    if [ ! -e "/sys/class/net/$IFACE" ]; then
      echo "ERROR: Interfaz $IFACE inexistente."
      exit 1
    fi

    DRIVER="$("$READLINK" -f "/sys/class/net/$IFACE/device/driver" || true)"
    case "$DRIVER" in
      */rtw88_8723de)
        echo "RTL8723DE detectada."
        ;;
      *)
        echo "ERROR: Controlador inesperado: $DRIVER"
        exit 1
        ;;
    esac

    CURRENT="$("$IW" dev "$IFACE" info | "$AWK" '$1 == "type" {print $2; exit}')"
    if [ "$CURRENT" = "monitor" ]; then
      echo "ERROR: $IFACE ya esta en monitor fuera del servicio."
      echo "Restaura primero el modo managed y vuelve a ejecutar wifi-monitor start."
      exit 1
    fi

    # Read the associated AP's frequency before NetworkManager disconnects it.
    LINK_INFO="$("$IW" dev "$IFACE" link || true)"
    AP_FREQUENCY="$(printf '%s\n' "$LINK_INFO" | "$AWK" '$1 == "freq:" {print $2; exit}')"

    if [ -z "$FIXED_CHANNEL" ] && [ -z "$AP_FREQUENCY" ]; then
      echo "ERROR: No hay una conexion Wi-Fi activa para detectar el canal."
      echo "Conectate primero a tu AP o configura my.wifiMonitor.channel."
      exit 1
    fi

    PROFILE="$("$NMCLI" -g GENERAL.CONNECTION device show "$IFACE" 2>/dev/null | "$HEAD" -n 1 || true)"
    PROFILE="''${PROFILE:---}"

    if [ -e "$STATE" ]; then
      echo "ERROR: Existe estado previo en $STATE. Ejecuta wifi-monitor stop o revisa el estado del servicio."
      exit 1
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

    if [ -n "$FIXED_CHANNEL" ]; then
      echo "Fijando canal configurado: $FIXED_CHANNEL"
      "$IW" dev "$IFACE" set channel "$FIXED_CHANNEL"
      EXPECTED_CHANNEL="$FIXED_CHANNEL"
    else
      echo "Siguiendo la frecuencia del AP asociado: $AP_FREQUENCY MHz"
      "$IW" dev "$IFACE" set freq "$AP_FREQUENCY"
      EXPECTED_CHANNEL=""
    fi

    INFO="$("$IW" dev "$IFACE" info)"
    printf '%s\n' "$INFO"

    if [ -n "$EXPECTED_CHANNEL" ]; then
      if ! printf '%s\n' "$INFO" | "$GREP" -Eq "channel $EXPECTED_CHANNEL \("; then
        echo "ERROR: La interfaz no quedo en el canal $EXPECTED_CHANNEL."
        exit 1
      fi
    elif ! printf '%s\n' "$INFO" | "$GREP" -Fq "($AP_FREQUENCY MHz)"; then
      echo "ERROR: La interfaz no quedo en la frecuencia $AP_FREQUENCY MHz."
      exit 1
    fi

    trap - EXIT
    echo "MONITOR ACTIVADO. Canal/frecuencia verificados."
  '';

  monitorCli = pkgs.writeShellApplication {
    name = "wifi-monitor";
    runtimeInputs = [pkgs.systemd pkgs.sudo];
    text = ''
      SERVICE="rtl8723de-monitor.service"

      case "''${1:-status}" in
        start)
          exec sudo systemctl start "$SERVICE"
          ;;
        stop)
          exec sudo systemctl stop "$SERVICE"
          ;;
        restart)
          exec sudo systemctl restart "$SERVICE"
          ;;
        status)
          exec systemctl --no-pager status "$SERVICE"
          ;;
        -h|--help|help)
          echo "Usage: wifi-monitor {start|stop|restart|status}"
          echo "start: switch wlp2s0 to monitor on the current AP channel"
          echo "stop: restore managed mode and reconnect NetworkManager"
          ;;
        *)
          echo "Usage: wifi-monitor {start|stop|restart|status}" >&2
          exit 2
          ;;
      esac
    '';
  };
in {
  options.my.wifiMonitor = {
    enable = lib.mkEnableOption "RTL8723DE wireless monitor mode";

    interface = lib.mkOption {
      type = lib.types.str;
      default = "wlp2s0";
      description = "Wireless interface used for monitor mode.";
    };

    channel = lib.mkOption {
      type = lib.types.nullOr (lib.types.ints.between 1 233);
      default = null;
      description = ''
        Optional fixed monitor channel. When null, follow the frequency of the
        currently associated access point at service start.
      '';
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

      environment.systemPackages = [monitorCli];
    })
  ];
}
