# niri + Dux glue: the only place that knows both components.
{
  config,
  lib,
  ...
}: let
  # The cheatsheet picker is the Sway script with only the focus query changed.
  getApp =
    builtins.replaceStrings
    [
      "swaymsg -t get_tree | jq -r"
      "  | ..\n  | select(.focused? == true)\n"
      "(.name // \"\" | ascii_downcase)"
    ]
    [
      "niri msg -j focused-window | jq -r"
      "  | (. // {})\n"
      "(.title // \"\" | ascii_downcase)"
    ]
    (builtins.readFile ../sway-dux/scripts/get_app.sh);
  screenCaptureBinding = lib.optionalString (builtins.elem "screenCaptureToolbar" config.my.desktop.dux.plugins) ''
    Ctrl+Mod5+Shift+S { spawn "dms" "ipc" "call" "screenCaptureToolbar" "open"; }
  '';
in {
  my.desktop.niri.binds = lib.mkAfter ((builtins.readFile ./binds.kdl) + screenCaptureBinding);

  xdg.configFile."niri/scripts/get_app.sh" = {
    text = getApp;
    executable = true;
  };
}
