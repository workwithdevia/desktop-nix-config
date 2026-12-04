# Audio stack: PipeWire + WirePlumber
#
# - PipeWire manages audio (and video) in a unified way.
# - WirePlumber acts as the session/policy manager and is enabled automatically
#   when `services.pipewire` is enabled (the nixpkgs backend default).
# - `alsa.enable` integrates ALSA with PipeWire.
{
  services.pipewire = {
    enable = true;
    pulse.enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    wireplumber.enable = true;

    # Simultaneous output: USB + 3.5 mm jack
    extraConfig.pipewire."10-combined-output" = {
      "context.modules" = [
        {
          name = "libpipewire-module-combine-stream";

          args = {
            "combine.mode" = "sink";
            "node.name" = "combined_usb_jack";
            "node.description" = "USB + Jack 3.5 mm";

            "combine.latency-compensate" = true;

            "combine.props" = {
              "audio.position" = ["FL" "FR"];
            };

            "stream.props" = {
              "stream.dont-remix" = true;
            };

            "stream.rules" = [
              # USB C-Media
              {
                matches = [
                  {
                    "media.class" = "Audio/Sink";
                    "node.name" = "~alsa_output\\.usb-C-Media_Electronics_Inc.*";
                  }
                ];

                actions = {
                  "create-stream" = {
                    "audio.position" = ["FL" "FR"];
                    "combine.audio.position" = ["FL" "FR"];
                  };
                };
              }

              # Jack 3.5 mm integrado
              {
                matches = [
                  {
                    "media.class" = "Audio/Sink";
                    "node.name" = "alsa_output.pci-0000_00_1f.3.analog-stereo";
                  }
                ];

                actions = {
                  "create-stream" = {
                    "audio.position" = ["FL" "FR"];
                    "combine.audio.position" = ["FL" "FR"];
                  };
                };
              }
            ];
          };
        }
      ];
    };
  };
}
