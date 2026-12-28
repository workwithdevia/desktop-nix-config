{
  lib,
  hostMetadata,
  ...
}:
lib.mkIf (hostMetadata.features.libvirt or false) {
  # Enable the virtualisation daemon.
  virtualisation.libvirtd.enable = true;

  # Passwordless permissions to start/stop libvirtd on demand.
  security.sudo.extraRules = [
    {
      users = [hostMetadata.primaryUser];
      commands = [
        {
          command = "/run/current-system/sw/bin/systemctl start libvirtd";
          options = ["NOPASSWD"];
        }
        {
          command = "/run/current-system/sw/bin/systemctl stop libvirtd";
          options = ["NOPASSWD"];
        }
      ];
    }
  ];
}
