{
  lib,
  pkgs,
  ...
}: let
  baseSettings = builtins.fromJSON (
    builtins.readFile ../home/desktop/dux-shell/config/settings.json
  );

  sessionFile = ../home/desktop/dux-shell/config/session.json;

  baseSessions =
    if builtins.pathExists sessionFile
    then builtins.fromJSON (builtins.readFile sessionFile)
    else {};

  laptopSessions =
    baseSessions
    // {
      # Forzar modo claro.
      isLightMode = true;
    };

  laptopSettings =
    baseSettings
    // {
      # No sincronizar automáticamente el modo de color.
      currentThemeName = "pink";
      syncModeWithPortal = false;

      # Activar batería exclusivamente en el portátil.
      barConfigs = map (
        bar:
          bar
          // {
            rightWidgets = map (
              w:
                if (w.id or "") == "battery"
                then w // {enabled = true;}
                else w
            ) (bar.rightWidgets or []);
          }
      ) (baseSettings.barConfigs or []);

      # Ocultar el interruptor de Dark Mode.
      controlCenterWidgets = map (
        widget:
          if (widget.id or "") == "darkMode"
          then widget // {enabled = false;}
          else widget
      ) (baseSettings.controlCenterWidgets or []);
    };
in {
  home.file.".config/dms/settings.json".source = lib.mkForce (
    pkgs.writeText
    "dms-settings-laptop.json"
    (builtins.toJSON laptopSettings)
  );

  home.file.".local/state/DankMaterialShell/session.json".source = lib.mkForce (
    pkgs.writeText
    "dms-session-laptop.json"
    (builtins.toJSON laptopSessions)
  );
}
