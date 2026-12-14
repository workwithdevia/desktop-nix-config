{hostname, ...}: {
  imports = [
    ../../profiles/common-home.nix
    ../../profiles/desktop-home.nix
  ];

  # Secretos cifrados del equipo.
  sops.defaultSopsFile = ../../../hosts/${hostname}/secrets.yaml;
}
