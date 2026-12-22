# Disable the former system-level spotDL service.
# The supported interface is now a manual Home Manager user service:
# `download start`.
{lib, ...}: {
  systemd.services.spotdl-web.enable = lib.mkForce false;
}
