{hostname, ...}: {
  imports = [../common/home.nix];

  # Hechos del hardware; cada escritorio los traduce.
  my.desktop = {
    hasBattery = true;
    touchpad.enable = true;
  };

  # Secretos cifrados del equipo.
  sops.defaultSopsFile = ../../../hosts/${hostname}/secrets.yaml;
}
