{
  pkgs,
  lib,
  hostMetadata ? {},
  ...
}: let
  # ============================================================
  # GENERAL PARAMETERS
  # ============================================================
  # LADSPA limiter (swh-plugins) with input gain.
  enableLimiter = hostMetadata.settings.realtekALC897.limiter or true;
  limiterPlugin = "${pkgs.ladspaPlugins}/lib/ladspa/fast_lookahead_limiter_1913.so";

  # Limiter ceiling in dBFS.
  limitDb = -1.0;

  # Mode applied automatically at login:
  # "music" | "cine" | "usb-jack"
  defaultMode = hostMetadata.settings.realtekALC897.defaultMode or "music";

  profiles = import ./profiles.nix;
  mkSurround = import ./filter-chain.nix {inherit enableLimiter limiterPlugin limitDb;};
  inherit (import ./scripts.nix {inherit pkgs profiles;}) realtekMixerSetup realtekAudioMode;
in
  lib.mkIf (hostMetadata.features.realtekALC897 or false) {
    environment.systemPackages = [
      realtekAudioMode
    ];

    services.pipewire = {
      extraConfig.pipewire = {
        # 1. USB + JACK
        "10-combined-usb-jack" = {
          "context.modules" = [
            {
              name = "libpipewire-module-combine-stream";

              args = {
                "combine.mode" = "sink";
                "node.name" = "combined_usb_jack";
                "node.description" = "USB + JACK 3.5 mm";

                "combine.latency-compensate" = true;

                "combine.props" = {
                  "audio.position" = ["FL" "FR"];
                };

                "stream.props" = {
                  "stream.dont-remix" = true;
                };

                "stream.rules" = [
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

                  {
                    matches = [
                      {
                        "media.class" = "Audio/Sink";
                        "node.name" = "realtek_surround_40";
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

        # 2. VIRTUAL SURROUND 4.0: MUSIC AND MOVIES
        "30-realtek-surround-filter-chains" = {
          "context.modules" = [
            (mkSurround profiles.music)
            (mkSurround profiles.cine)
          ];
        };
      };

      # 3. PHYSICAL REALTEK ALSA SINK (the only one that opens the 4-channel PCM)
      extraConfig.pipewire-pulse."20-realtek-hardware" = {
        "pulse.cmd" = [
          {
            "cmd" = "load-module";

            "args" =
              "module-alsa-sink"
              + " sink_name=realtek_surround_40"
              + " device=hw:PCH,0"
              + " format=s16le"
              + " rate=48000"
              + " channels=4"
              + " channel_map=front-left,front-right,rear-left,rear-right"
              + " sink_properties=device.description=Realtek_Surround_4.0";
          }
        ];
      };

      # 4. WIREPLUMBER: stop it from managing the Realtek card.
      #    module-alsa-sink opens the PCM and you control the mixer with
      #    amixer; if WirePlumber (ACP) also manages it, it restores saved routes /
      #    volumes and overwrites your values after it starts.
      #    NOTE: this also removes the microphone / line-in of that card.
      #    Check the name with:  pactl list cards short
      wireplumber.extraConfig."10-disable-realtek-card" = {
        "monitor.alsa.rules" = [
          {
            matches = [
              {
                "device.name" = "alsa_card.pci-0000_00_1f.3";
              }
            ];

            actions = {
              "update-props" = {
                "device.disabled" = true;
              };
            };
          }
        ];
      };
    };

    # ============================================================
    # USER SERVICES
    # ============================================================
    systemd.user.services = {
      # 1) Prepares the ALSA mixer (Channel Mode 4ch, volumes).
      realtek-alc897-mixer = {
        description = "Configure Realtek ALC897 output routing";

        wantedBy = ["default.target"];

        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = "${realtekMixerSetup}";
        };
      };

      # 2) pipewire-pulse (which opens hw:PCH,0 with 4 channels) waits for the
      #    mixer, no matter who starts it or when.
      pipewire-pulse = {
        wants = ["realtek-alc897-mixer.service"];
        after = ["realtek-alc897-mixer.service"];
      };

      # 3) Applies the chosen mode once the audio stack is up.
      realtek-audio-mode-login = {
        description = "Apply Realtek audio mode at login";

        wantedBy = ["default.target"];

        wants = [
          "pipewire.service"
          "wireplumber.service"
          "pipewire-pulse.service"
        ];

        after = [
          "pipewire.service"
          "wireplumber.service"
          "pipewire-pulse.service"
          "realtek-alc897-mixer.service"
        ];

        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          # Margin for WirePlumber to finish linking nodes.
          ExecStartPre = "${pkgs.coreutils}/bin/sleep 3";
          ExecStart = "${realtekAudioMode}/bin/realtek-audio-mode ${defaultMode}";
        };
      };
    };
  }
