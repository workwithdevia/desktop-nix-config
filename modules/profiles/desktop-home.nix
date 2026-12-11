# Profile: desktop-home — Home Manager extras for pc-wwd (rclone, multi-monitor)
{config, ...}: {
  sops.secrets = {
    # Rclone
    "rclone/config" = {};

    "openrouter-api-key" = {};
  };
}
