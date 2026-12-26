{hostname, ...}: {
  imports = [../common/home.nix];

  # Hardware facts; each desktop translates them.
  my.desktop = {
    hasBattery = true;
    touchpad.enable = true;
  };

  # Encrypted secrets of the machine.
  sops.defaultSopsFile = ../../../hosts/${hostname}/secrets.yaml;
}
