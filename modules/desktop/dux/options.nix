# Dux Shell preferences. Declared on every host: if the composition
# does not use Dux, they are ignored instead of breaking evaluation.
{
  config,
  lib,
  ...
}: {
  options.my.desktop.dux = {
    theme = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Dux Shell theme; null keeps the one in settings.json.";
    };
    lightMode = lib.mkEnableOption "the fixed light mode in Dux Shell";
    battery = lib.mkOption {
      type = lib.types.bool;
      default = config.my.desktop.hasBattery;
      description = "Shows the battery widget.";
    };
  };
}
