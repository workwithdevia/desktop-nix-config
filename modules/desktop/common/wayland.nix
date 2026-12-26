# NixOS settings common to any Wayland compositor.
{
  # Native Electron/Chromium on Wayland.
  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  environment.pathsToLink = [
    "/share/applications"
    "/share/xdg-desktop-portal"
  ];
}
