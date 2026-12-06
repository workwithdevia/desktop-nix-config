{lib, ...}: let
  cheatsheetDir = ./config/cheatsheets;

  # Cada <app>.json de config/cheatsheets se enlaza solo en ~/.config/dms/cheatsheets.
  # El nombre del archivo debe coincidir con lo que imprime get_app.sh de Sway.
  cheatsheets =
    lib.filterAttrs
    (name: type: type == "regular" && lib.hasSuffix ".json" name)
    (builtins.readDir cheatsheetDir);
in {
  home.file =
    {
      # Dux Shell configuration
      ".local/state/dms/session.json".source = ./config/session.json;
      ".config/dms/settings.json".source = ./config/settings.json;
    }
    // lib.mapAttrs'
    (name: _:
      lib.nameValuePair ".config/dms/cheatsheets/${name}" {
        source = cheatsheetDir + "/${name}";
      })
    cheatsheets;
}
