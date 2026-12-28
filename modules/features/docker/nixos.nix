{
  lib,
  hostMetadata,
  ...
}:
lib.mkIf (hostMetadata.features.docker or false) {
  virtualisation.docker.enable = true;
  # Podman cannot provide the `docker` command while Docker is installed.
  virtualisation.podman.dockerCompat = lib.mkForce false;
  networking.firewall.trustedInterfaces = ["docker0"];

  security.sudo.extraRules = [
    {
      users = [hostMetadata.primaryUser];
      commands = [
        {
          command = "/run/current-system/sw/bin/systemctl start docker";
          options = ["NOPASSWD"];
        }
        {
          command = "/run/current-system/sw/bin/systemctl stop docker";
          options = ["NOPASSWD"];
        }
      ];
    }
  ];
}
