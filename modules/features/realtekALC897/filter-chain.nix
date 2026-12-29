# PipeWire filter-chain generator: stereo input to 4.0 output.
{
  enableLimiter,
  limiterPlugin,
  limitDb,
}: let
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

    # Stereo output stage (limiter with gain).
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
        # Front: sub-bass cut + brightness.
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

        # Rear matrix.
        (mix "mixRL" p.rearSame p.rearOpp)
        (mix "mixRR" p.rearSame p.rearOpp)

        # Rear left.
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

        # Rear right (different all-pass filters to decorrelate).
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
        "node.description" = "${p.description} (output)";
        "node.passive" = true;
        "node.autoconnect" = true;
        "target.object" = "realtek_surround_40";
        # Do not restore an old volume on the DSP output.
        "state.restore-props" = false;
        "audio.channels" = 4;
        "audio.position" = ["FL" "FR" "RL" "RR"];
        "stream.dont-remix" = true;
      };
    };
  };
in
  mkSurround
