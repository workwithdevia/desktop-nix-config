{hostname, ...}: {
  imports = [../common/home.nix];

  # Secretos cifrados del equipo.
  sops.defaultSopsFile = ../../../hosts/${hostname}/secrets.yaml;
}
