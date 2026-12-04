# Profile: desktop-home — Home Manager extras for pc-wwd (rclone, multi-monitor)
{config, ...}: {
  sops.secrets = {
    # Rclone
    "rclone/config" = {};

    "openrouter-api-key" = {};
  };

  services.rclone-google-drive = {
    enable = true;
    configFile = config.sops.secrets."rclone/config".path;
    mode = "bisync";
    remoteName = "gdrive";
    remoteRoot = "Backups";
    interval = "15m";
    directories = {
      Documents = {};
      Music = {};
      Images = {};
    };
  };
}
