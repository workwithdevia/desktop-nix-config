{hostname, ...}: {
  imports = [../common/home.nix];

  # Encrypted secrets of the machine.
  sops.defaultSopsFile = ../../../hosts/${hostname}/secrets.yaml;
  sops.secrets."openrouter-api-key" = {};
}
