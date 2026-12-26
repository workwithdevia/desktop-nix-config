# Machine facts, independent of the compositor. Set by the role.
{lib, ...}: {
  options.my.desktop = {
    hasBattery = lib.mkEnableOption "the machine battery";
    touchpad.enable = lib.mkEnableOption "the touchpad profile";
  };
}
