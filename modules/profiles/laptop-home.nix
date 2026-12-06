{
  lib,
  pkgs,
  ...
}: let
  baseSettings = builtins.fromJSON (
    builtins.readFile ../home/desktop/dux-shell/config/settings.json
  );

  # Dux Shell utiliza session.json en minúsculas.
  sessionFile = ../home/desktop/dux-shell/config/session.json;

  baseSessions = builtins.fromJSON (
    builtins.readFile sessionFile
  );

  # Solo el portátil fuerza el modo claro.
  laptopSessions =
    baseSessions
    // {
      isLightMode = true;
    };

  laptopSettings =
    baseSettings
    // {
      # Tema y sincronización de color.
      currentThemeName = "pink";
      syncModeWithPortal = false;

      # Activar el widget de batería.
      barConfigs = map (
        bar:
          bar
          // {
            rightWidgets = map (
              widget:
                if (widget.id or "") == "battery"
                then widget // {enabled = true;}
                else widget
            ) (bar.rightWidgets or []);
          }
      ) (baseSettings.barConfigs or []);

      # Deshabilitar completamente el interruptor de Dark Mode.
      controlCenterWidgets = map (
        widget:
          if (widget.id or "") == "darkMode"
          then widget // {enabled = false;}
          else widget
      ) (baseSettings.controlCenterWidgets or []);
    };
in {
  # HP Elantech Touchpad.
  # Habilitar tap-to-click, clic por dedos y desplazamiento.
  wayland.windowManager.sway.config.input."type:touchpad" = {
    tap = "enabled";
    tap_button_map = "lrm";

    click_method = "clickfinger";
    clickfinger_button_map = "lrm";

    scroll_method = "two_finger";
    natural_scroll = "disabled";

    dwt = "enabled";
    drag = "enabled";
  };

  # Forzar reemplazo de configuraciones antiguas.
  home.file.".config/dms/settings.json" = {
    source = lib.mkForce (
      pkgs.writeText
      "dms-settings-laptop.json"
      (builtins.toJSON laptopSettings)
    );

    force = true;
  };

  # IMPORTANTE: ruta correcta, dms en minúsculas.
  home.file.".local/state/dms/session.json" = {
    source = lib.mkForce (
      pkgs.writeText
      "dms-session-laptop.json"
      (builtins.toJSON laptopSessions)
    );

    force = true;
  };
}
