# Pegamento Sway + Dux: lo único que conoce a ambos componentes.
{lib, ...}: {
  xdg.configFile = {
    "sway/config.d/keymaps".text = lib.mkAfter (builtins.readFile ./keymaps);

    "sway/scripts" = {
      source = ./scripts;
      recursive = true;
      executable = true;
    };
  };
}
