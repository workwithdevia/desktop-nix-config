{
  pkgs,
  username,
  ...
}: {
  programs.sway = {
    enable = true;
    package = pkgs.swayfx;
  };

  environment.pathsToLink = [
    "/share/applications"
    "/share/xdg-desktop-portal"
  ];

  services.displayManager.dux-greeter = {
    enable = true;
    configHome = "/home/${username}";
    compositor.name = "sway";
  };

  # Ensure correct permissions for the private Dux Greeter cache.
  systemd.tmpfiles.settings."10-dms-greeter-cache" = {
    "/var/lib/dms-greeter/.cache".d = {
      user = "dms-greeter";
      group = "dms-greeter";
      mode = "0700";
    };
  };

  programs.gpu-screen-recorder.enable = true;
}
