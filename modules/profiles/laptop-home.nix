# Profile: laptop-home — Home Manager extras for pc-portatil (single eDP-1 display)
{
  lib,
  pkgs,
  ...
}: let
  # Adjust this relative path to the location of the base settings.json.
  baseSettings = builtins.fromJSON (builtins.readFile ../home/desktop/dux-shell/config/settings.json);

  laptopSettings =
    baseSettings
    // {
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
    };
in {
  # Override settings.json only on pc-portatil with the battery widget enabled.
  home.file.".config/dms/settings.json".source = lib.mkForce (
    pkgs.writeText "dms-settings-laptop.json" (builtins.toJSON laptopSettings)
  );
}
