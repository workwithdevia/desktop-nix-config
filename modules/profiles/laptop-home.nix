{
  lib,
  pkgs,
  ...
}: let
  baseSettings = builtins.fromJSON (
    builtins.readFile ../home/desktop/dux-shell/config/settings.json
  );

  laptopSettings =
    baseSettings
    // {
      # No sincronizar automáticamente el modo de color.
      currentThemeName = "pink";
      currentThemeCategory = "generic";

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
}
