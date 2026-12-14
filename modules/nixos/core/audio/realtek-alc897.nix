{
  pkgs,
  lib,
  hostMetadata ? {},
  ...
}: let
  # ============================================================
  # PARAMETROS GENERALES
  # ============================================================
  # Limitador LADSPA (swh-plugins) con ganancia de entrada.
  enableLimiter = true;
  limiterPlugin = "${pkgs.ladspaPlugins}/lib/ladspa/fast_lookahead_limiter_1913.so";

  # Techo del limitador en dBFS.
  limitDb = -1.0;

  # Modo que se aplica automaticamente al iniciar sesion:
  # "music" | "cine" | "usb-jack"
  defaultMode = "music";

  # ============================================================
  # PERFILES DE SURROUND (4.0: FL FR RL RR)
  #
  #   RL = retardo( filtros( rearSame*L + rearOpp*R ) )
  #   RR = retardo( filtros( rearSame*R + rearOpp*L ) )
  #
  # makeupDb : ganancia general (bajar si suena aplastado)
  # rearDb   : ganancia extra solo para los traseros
  # bassCutHz: corta graves que los parlantes de 3 W no reproducen
  # ============================================================

  profiles = {
    music = {
      nodeName = "realtek_surround_music";
      description = "Surround Musica 4.0";
      priority = 1200;

      makeupDb = 9.0;
      rearDb = 4.0;
      releaseS = 0.4;

      bassCutHz = 90.0;
      trebleHz = 9000.0;
      trebleDb = 1.5;

      dialogGain = 0.0;

      rearSame = 0.90;
      rearOpp = -0.25;
      rearHpHz = 160.0;
      rearLpHz = 8000.0;
      rearDelayS = 0.014;
    };

    cine = {
      nodeName = "realtek_surround_cine";
      description = "Surround Cine 4.0";
      priority = 1100;

      makeupDb = 10.0;
      rearDb = 4.0;
      releaseS = 0.3;

      bassCutHz = 90.0;
      trebleHz = 8000.0;
      trebleDb = 1.0;

      # Refuerza las voces (centro fantasma).
      dialogGain = 0.6;

      rearSame = 1.00;
      rearOpp = -0.35;
      rearHpHz = 120.0;
      rearLpHz = 7000.0;
      rearDelayS = 0.022;
    };
  };

  # ============================================================
  # GENERADOR DE FILTER-CHAIN
  # Entrada estereo -> DSP -> sink fisico realtek_surround_40.
  # ============================================================

  mkSurround = p: let
    at = builtins.elemAt;

    copy = name: {
      type = "builtin";
      inherit name;
      label = "copy";
    };

    mix = name: g1: g2: {
      type = "builtin";
      inherit name;
      label = "mixer";
      control = {
        "Gain 1" = g1;
        "Gain 2" = g2;
      };
    };

    bq = name: label: control: {
      type = "builtin";
      inherit name label control;
    };

    delay = name: sec: {
      type = "builtin";
      inherit name;
      label = "delay";
      config = {
        "max-delay" = 1.0;
      };
      control = {
        "Delay (s)" = sec;
      };
    };

    # n0:Out -> n1:In -> n2:In ...
    seq = names:
      builtins.genList
      (i: {
        output = "${at names i}:Out";
        input = "${at names (i + 1)}:In";
      })
      (builtins.length names - 1);

    # Etapa de salida estereo (limitador con ganancia).
    stage = name: gainDb:
      if enableLimiter
      then {
        nodes = [
          {
            type = "ladspa";
            inherit name;
            plugin = limiterPlugin;
            label = "fastLookaheadLimiter";
            control = {
              "Input gain (dB)" = gainDb;
              "Limit (dB)" = limitDb;
              "Release time (s)" = p.releaseS;
            };
          }
        ];
        in1 = "${name}:Input 1";
        in2 = "${name}:Input 2";
        out1 = "${name}:Output 1";
        out2 = "${name}:Output 2";
      }
      else {
        nodes = [
          (copy "${name}1")
          (copy "${name}2")
        ];
        in1 = "${name}1:In";
        in2 = "${name}2:In";
        out1 = "${name}1:Out";
        out2 = "${name}2:Out";
      };

    front = stage "limF" p.makeupDb;
    rear = stage "limR" (p.makeupDb + p.rearDb);

    hasDialog = p.dialogGain > 0.0;

    dialogNodes =
      if hasDialog
      then [
        (mix "dlgSum" 0.5 0.5)
        (bq "dlgBp" "bq_bandpass" {
          "Freq" = 2500.0;
          "Q" = 0.8;
        })
        (mix "fMixL" 1.0 p.dialogGain)
        (mix "fMixR" 1.0 p.dialogGain)
      ]
      else [];

    dialogLinks =
      if hasDialog
      then [
        {
          output = "srcL:Out";
          input = "dlgSum:In 1";
        }
        {
          output = "srcR:Out";
          input = "dlgSum:In 2";
        }
        {
          output = "dlgSum:Out";
          input = "dlgBp:In";
        }
        {
          output = "srcL:Out";
          input = "fMixL:In 1";
        }
        {
          output = "dlgBp:Out";
          input = "fMixL:In 2";
        }
        {
          output = "srcR:Out";
          input = "fMixR:In 1";
        }
        {
          output = "dlgBp:Out";
          input = "fMixR:In 2";
        }
      ]
      else [];

    headL =
      if hasDialog
      then "fMixL"
      else "srcL";
    headR =
      if hasDialog
      then "fMixR"
      else "srcR";

    nodes =
      [
        (copy "srcL")
        (copy "srcR")
      ]
      ++ dialogNodes
      ++ [
        # Frontales: corte de subgraves + brillo.
        (bq "fHpL" "bq_highpass" {
          "Freq" = p.bassCutHz;
          "Q" = 0.707;
        })
        (bq "fHsL" "bq_highshelf" {
          "Freq" = p.trebleHz;
          "Q" = 0.7;
          "Gain" = p.trebleDb;
        })
        (bq "fHpR" "bq_highpass" {
          "Freq" = p.bassCutHz;
          "Q" = 0.707;
        })
        (bq "fHsR" "bq_highshelf" {
          "Freq" = p.trebleHz;
          "Q" = 0.7;
          "Gain" = p.trebleDb;
        })

        # Matriz trasera.
        (mix "mixRL" p.rearSame p.rearOpp)
        (mix "mixRR" p.rearSame p.rearOpp)

        # Trasero izquierdo.
        (bq "rHpL" "bq_highpass" {
          "Freq" = p.rearHpHz;
          "Q" = 0.707;
        })
        (bq "rLpL" "bq_lowpass" {
          "Freq" = p.rearLpHz;
          "Q" = 0.707;
        })
        (bq "rA1L" "bq_allpass" {
          "Freq" = 500.0;
          "Q" = 0.6;
        })
        (bq "rA2L" "bq_allpass" {
          "Freq" = 2200.0;
          "Q" = 0.6;
        })
        (delay "rDelL" p.rearDelayS)

        # Trasero derecho (all-pass distintos para decorrelar).
        (bq "rHpR" "bq_highpass" {
          "Freq" = p.rearHpHz;
          "Q" = 0.707;
        })
        (bq "rLpR" "bq_lowpass" {
          "Freq" = p.rearLpHz;
          "Q" = 0.707;
        })
        (bq "rA1R" "bq_allpass" {
          "Freq" = 700.0;
          "Q" = 0.6;
        })
        (bq "rA2R" "bq_allpass" {
          "Freq" = 3100.0;
          "Q" = 0.6;
        })
        (delay "rDelR" (p.rearDelayS + 0.003))
      ]
      ++ front.nodes
      ++ rear.nodes;

    links =
      dialogLinks
      ++ seq [headL "fHpL" "fHsL"]
      ++ seq [headR "fHpR" "fHsR"]
      ++ [
        {
          output = "fHsL:Out";
          input = front.in1;
        }
        {
          output = "fHsR:Out";
          input = front.in2;
        }
        {
          output = "srcL:Out";
          input = "mixRL:In 1";
        }
        {
          output = "srcR:Out";
          input = "mixRL:In 2";
        }
        {
          output = "srcR:Out";
          input = "mixRR:In 1";
        }
        {
          output = "srcL:Out";
          input = "mixRR:In 2";
        }
      ]
      ++ seq ["mixRL" "rHpL" "rLpL" "rA1L" "rA2L" "rDelL"]
      ++ seq ["mixRR" "rHpR" "rLpR" "rA1R" "rA2R" "rDelR"]
      ++ [
        {
          output = "rDelL:Out";
          input = rear.in1;
        }
        {
          output = "rDelR:Out";
          input = rear.in2;
        }
      ];
  in {
    name = "libpipewire-module-filter-chain";

    args = {
      "node.description" = p.description;
      "media.name" = p.description;

      "filter.graph" = {
        inherit nodes links;

        inputs = ["srcL:In" "srcR:In"];

        outputs = [
          front.out1
          front.out2
          rear.out1
          rear.out2
        ];
      };

      "capture.props" = {
        "node.name" = p.nodeName;
        "node.description" = p.description;
        "media.class" = "Audio/Sink";
        "audio.channels" = 2;
        "audio.position" = ["FL" "FR"];
        "priority.session" = p.priority;
      };

      "playback.props" = {
        "node.name" = "effect_output.${p.nodeName}";
        "node.description" = "${p.description} (salida)";
        "node.passive" = true;
        "node.autoconnect" = true;
        "target.object" = "realtek_surround_40";
        # No restaurar un volumen viejo en la salida del DSP.
        "state.restore-props" = false;
        "audio.channels" = 4;
        "audio.position" = ["FL" "FR" "RL" "RR"];
        "stream.dont-remix" = true;
      };
    };
  };

  # ============================================================
  # ALC897: modo inicial = USB + JACK frontal
  # Corre ANTES de que pipewire-pulse abra el PCM de 4 canales.
  # ============================================================

  realtekMixerSetup = pkgs.writeShellScript "realtek-alc897-setup" ''
    set -euo pipefail

    AMIXER="${pkgs.alsa-utils}/bin/amixer"

    "$AMIXER" -c PCH sset 'Auto-Mute Mode' Disabled
    "$AMIXER" -c PCH sset 'Channel Mode' 4ch

    "$AMIXER" -c PCH sset 'Master' 87 unmute

    "$AMIXER" -c PCH sset 'Headphone' 0 mute
    "$AMIXER" -c PCH sset 'Front' 87 unmute
    "$AMIXER" -c PCH sset 'Surround' 87 unmute
  '';

  # ============================================================
  # Selector de perfiles:
  #   realtek-audio-mode usb-jack|music|cine  (surround = music)
  # ============================================================

  realtekAudioMode = pkgs.writeShellScriptBin "realtek-audio-mode" ''
    set -euo pipefail

    AMIXER="${pkgs.alsa-utils}/bin/amixer"
    PACTL="${pkgs.pulseaudio}/bin/pactl"
    AWK="${pkgs.gawk}/bin/awk"
    SLEEP="${pkgs.coreutils}/bin/sleep"
    GREP="${pkgs.gnugrep}/bin/grep"

    if [ "$#" -ne 1 ]; then
      echo "Uso: realtek-audio-mode usb-jack|music|cine"
      exit 2
    fi

    wait_for_sink() {
      wanted="$1"
      attempt=0

      while [ "$attempt" -lt 30 ]; do
        if "$PACTL" list short sinks |
          "$AWK" -v wanted="$wanted" \
            '$2 == wanted { found=1 } END { exit !found }'; then
          return 0
        fi

        attempt=$((attempt + 1))
        "$SLEEP" 1
      done

      echo "ERROR: No se encontro el sink $wanted" >&2
      "$PACTL" list short sinks >&2
      return 1
    }

    activate_surround() {
      sink="$1"

      "$AMIXER" -c PCH sset 'Headphone' 0 mute
      "$AMIXER" -c PCH sset 'Front' 87 unmute
      "$AMIXER" -c PCH sset 'Surround' 87 unmute

      # El sink fisico tambien debe estar al 100%.
      wait_for_sink realtek_surround_40
      "$PACTL" set-sink-mute realtek_surround_40 0
      "$PACTL" set-sink-volume realtek_surround_40 100%

      wait_for_sink "$sink"
      "$PACTL" set-default-sink "$sink"
      "$PACTL" set-sink-mute "$sink" 0
      "$PACTL" set-sink-volume "$sink" 100%
    }

    "$AMIXER" -c PCH sset 'Auto-Mute Mode' Disabled
    "$AMIXER" -c PCH sset 'Channel Mode' 4ch
    "$AMIXER" -c PCH sset 'Master' 87 unmute

    case "$1" in

      usb-jack)
        echo "Activando USB + JACK frontal..."

        "$AMIXER" -c PCH sset 'Headphone' 87 unmute
        "$AMIXER" -c PCH sset 'Front' 0 mute
        "$AMIXER" -c PCH sset 'Surround' 0 mute

        wait_for_sink combined_usb_jack

        "$PACTL" set-default-sink combined_usb_jack
        "$PACTL" set-sink-mute combined_usb_jack 0
        "$PACTL" set-sink-volume combined_usb_jack 70%
        ;;

      music | surround)
        echo "Activando Surround 4.0 (musica)..."
        activate_surround ${profiles.music.nodeName}
        ;;

      cine)
        echo "Activando Surround 4.0 (cine)..."
        activate_surround ${profiles.cine.nodeName}
        ;;

      *)
        echo "Modo desconocido: $1"
        echo "Opciones: usb-jack | music | cine"
        exit 2
        ;;
    esac

    echo
    echo "========== MODO ACTIVADO =========="
    "$PACTL" info | "$GREP" 'Default Sink:'
    "$AMIXER" -c PCH sget 'Headphone'
    "$AMIXER" -c PCH sget 'Front'
    "$AMIXER" -c PCH sget 'Surround'
  '';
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

        # 2. SURROUND VIRTUAL 4.0: MUSICA Y CINE
        "30-realtek-surround-filter-chains" = {
          "context.modules" = [
            (mkSurround profiles.music)
            (mkSurround profiles.cine)
          ];
        };
      };

      # 3. SINK ALSA FISICO REALTEK (unico que abre el PCM de 4 canales)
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

      # 4. WIREPLUMBER: sacar la tarjeta Realtek de su gestion.
      #    El PCM lo abre module-alsa-sink y el mezclador lo manejas tu con
      #    amixer; si WirePlumber (ACP) tambien la gestiona, restaura rutas /
      #    volumenes guardados y pisa tus valores despues de que arranca.
      #    OJO: esto tambien quita el microfono / line-in de esa tarjeta.
      #    Verifica el nombre con:  pactl list cards short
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
    # SERVICIOS DE USUARIO
    # ============================================================
    systemd.user.services = {
      # 1) Prepara el mezclador ALSA (Channel Mode 4ch, volumenes).
      realtek-alc897-mixer = {
        description = "Configure Realtek ALC897 output routing";

        wantedBy = ["default.target"];

        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = "${realtekMixerSetup}";
        };
      };

      # 2) pipewire-pulse (quien abre hw:PCH,0 a 4 canales) espera al
      #    mezclador, sin importar quien lo arranque ni cuando.
      pipewire-pulse = {
        wants = ["realtek-alc897-mixer.service"];
        after = ["realtek-alc897-mixer.service"];
      };

      # 3) Aplica el modo elegido cuando el stack de audio ya esta arriba.
      realtek-audio-mode-login = {
        description = "Aplicar modo de audio Realtek al iniciar sesion";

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
          # Margen para que WirePlumber termine de enlazar nodos.
          ExecStartPre = "${pkgs.coreutils}/bin/sleep 3";
          ExecStart = "${realtekAudioMode}/bin/realtek-audio-mode ${defaultMode}";
        };
      };
    };
  }
