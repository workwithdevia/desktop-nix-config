# Hechos del equipo, independientes del compositor. Los fija el rol.
{lib, ...}: {
  options.my.desktop = {
    hasBattery = lib.mkEnableOption "la batería del equipo";
    touchpad.enable = lib.mkEnableOption "el perfil de touchpad";
  };
}
