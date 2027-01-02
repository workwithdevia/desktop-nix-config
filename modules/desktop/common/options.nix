# Machine facts, independent of the compositor. Set by the role.
{lib, ...}: {
  options.my.desktop = {
    hasBattery = lib.mkEnableOption "the machine battery";
    touchpad.enable = lib.mkEnableOption "the touchpad profile";
    appearance.windowRadius = lib.mkOption {
      type = lib.types.ints.between 0 64;
      default = 16;
      description = "Shared Dux and Niri window corner radius in logical pixels.";
    };
  };
}
