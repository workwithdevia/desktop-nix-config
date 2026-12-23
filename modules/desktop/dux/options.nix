# Preferencias de Dux Shell. Se declaran en todos los hosts: si la composición
# no usa Dux, se ignoran en lugar de romper la evaluación.
{
  config,
  lib,
  ...
}: {
  options.my.desktop.dux = {
    theme = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Tema de Dux Shell; null conserva el de settings.json.";
    };
    lightMode = lib.mkEnableOption "el modo claro fijo en Dux Shell";
    battery = lib.mkOption {
      type = lib.types.bool;
      default = config.my.desktop.hasBattery;
      description = "Muestra el widget de batería.";
    };
  };
}
