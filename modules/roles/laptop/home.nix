{hostname, ...}: {
  imports = [
    ../../profiles/common-home.nix
    ../../profiles/laptop-home.nix
  ];

  # Secretos cifrados del equipo.
  sops.defaultSopsFile = ../../../hosts/${hostname}/secrets.yaml;
}
