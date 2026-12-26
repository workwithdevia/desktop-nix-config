# Sway + Dux glue: the only place that knows both components.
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
