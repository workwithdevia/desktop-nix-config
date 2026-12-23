# Distribución definida en hosts/<host>/meta.nix (keyboard).
{
  hostMetadata,
  lib,
  ...
}: let
  inherit (hostMetadata) keyboard;
  overridden = keyboard.systemLayout != null;
in {
  console.keyMap =
    if keyboard.consoleKeyMap != null
    then keyboard.consoleKeyMap
    else keyboard.layout;

  services.xserver.xkb = {
    layout =
      if overridden
      then keyboard.systemLayout
      else keyboard.layout;
    variant =
      if overridden
      then ""
      else keyboard.variant;
    options = lib.mkIf (keyboard.options != "") keyboard.options;
  };
}
