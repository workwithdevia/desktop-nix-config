# Perfil: laptop-home — Home Manager extras para pc-portatil (display único eDP-1)
{
  lib,
  pkgs,
  ...
}: let
  # Ajusta esta ruta relativa a donde viva tu settings.json base
  baseSettings = builtins.fromJSON (builtins.readFile ../home/desktop/dank-material-shell/config/settings.json);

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
  xdg.configFile."sway/config.d/host-displays".text = ''
    # Display Settings para portátil
    output eDP-1 pos 0 0 res 1920x1080
    workspace 1 output eDP-1
  '';

  # Sobrescribe settings.json solo en pc-portatil con el widget de batería activo
  home.file.".config/DankMaterialShell/settings.json".source = lib.mkForce (
    pkgs.writeText "dms-settings-laptop.json" (builtins.toJSON laptopSettings)
  );
}
