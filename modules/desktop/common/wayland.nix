# Ajustes NixOS comunes a cualquier compositor Wayland.
{
  # Electron/Chromium nativos en Wayland.
  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  environment.pathsToLink = [
    "/share/applications"
    "/share/xdg-desktop-portal"
  ];
}
