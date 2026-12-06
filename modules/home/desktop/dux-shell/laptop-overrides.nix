# Dux Shell: ajustes exclusivos del portátil (modo claro, tema rosa, batería).
{
  lib,
  pkgs,
  ...
}: let
  baseSettings = builtins.fromJSON (builtins.readFile ./config/settings.json);

  # Dux Shell utiliza session.json en minúsculas.
  baseSessions = builtins.fromJSON (builtins.readFile ./config/session.json);

  # Solo el portátil fuerza el modo claro.
  laptopSessions = baseSessions // {isLightMode = true;};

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
  # Forzar reemplazo de configuraciones antiguas.
  home.file.".config/dms/settings.json" = {
    source = lib.mkForce (pkgs.writeText "dms-settings-laptop.json" (builtins.toJSON laptopSettings));
    force = true;
  };

  # IMPORTANTE: ruta correcta, dms en minúsculas.
  home.file.".local/state/dms/session.json" = {
    source = lib.mkForce (pkgs.writeText "dms-session-laptop.json" (builtins.toJSON laptopSessions));
    force = true;
  };
}
