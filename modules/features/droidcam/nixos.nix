{
  config,
  lib,
  pkgs,
  hostMetadata,
  ...
}: let
  cfg = config.services.droidcam-client;
in {
  options.services.droidcam-client = {
    enable = lib.mkEnableOption "Local DroidCam CLI service (auto-connect)";

    ip = lib.mkOption {
      type = lib.types.str;
      description = "Phone IP address on the local network";
    };

    port = lib.mkOption {
      type = lib.types.int;
      default = 4747;
      description = "DroidCam connection port";
    };

    videoDevice = lib.mkOption {
      type = lib.types.str;
      default = "/dev/video0";
      description = "Path to the v4l2loopback device";
    };
  };

  config = lib.mkMerge [
    (lib.mkIf (hostMetadata.features.droidcam or false) {
      services.droidcam-client = {
        enable = true;
        ip = hostMetadata.network.droidcamAddress;
        inherit (hostMetadata.settings.droidcam) port;
      };
    })
    (lib.mkIf cfg.enable {
      # ============================================================
      # KERNEL MODULE & PACKAGES (native to NixOS)
      # ============================================================

      # Install the 'droidcam' package and load 'v4l2loopback' automatically.
      programs.droidcam.enable = true;

      # ============================================================
      # SYSTEMD SERVICE
      # ============================================================

      systemd.services.droidcam-client = {
        description = "DroidCam CLI Client Auto-Connect";

        # Attempt to connect only when the network is available.
        after = ["network-online.target"];
        wants = ["network-online.target"];
        wantedBy = ["multi-user.target"];

        serviceConfig = {
          Type = "simple";

          # Optional: run as your desktop user.
          # User = "operator";

          # Run the CLI client using the option values.
          ExecStart = "${pkgs.droidcam}/bin/droidcam-cli -video ${cfg.ip} ${toString cfg.port}";

          # Restart if the connection to the phone is lost.
          Restart = "always";
          RestartSec = "10s";
          TimeoutStopSec = "15s";
        };
      };
    })
  ];
}
