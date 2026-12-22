# El compositor del greeter lo fija cada composición.
{hostMetadata, ...}: {
  services.displayManager.dux-greeter = {
    enable = true;
    configHome = "/home/${builtins.head hostMetadata.users}";
  };

  # Ensure correct permissions for the private Dux Greeter cache.
  systemd.tmpfiles.settings."10-dms-greeter-cache" = {
    "/var/lib/dms-greeter/.cache".d = {
      user = "dms-greeter";
      group = "dms-greeter";
      mode = "0700";
    };
  };
}
