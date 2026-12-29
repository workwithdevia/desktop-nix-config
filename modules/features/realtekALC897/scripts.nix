# Mixer setup and the realtek-audio-mode command.
{
  pkgs,
  profiles,
}: let
  # ============================================================
  # ALC897: initial mode = USB + front JACK
  # Runs BEFORE pipewire-pulse opens the 4-channel PCM.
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
  # Profile selector:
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
      echo "Usage: realtek-audio-mode usb-jack|music|cine"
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

      echo "ERROR: Sink $wanted not found" >&2
      "$PACTL" list short sinks >&2
      return 1
    }

    activate_surround() {
      sink="$1"

      "$AMIXER" -c PCH sset 'Headphone' 0 mute
      "$AMIXER" -c PCH sset 'Front' 87 unmute
      "$AMIXER" -c PCH sset 'Surround' 87 unmute

      # The physical sink must also be at 100%.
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
        echo "Enabling USB + front JACK..."

        "$AMIXER" -c PCH sset 'Headphone' 87 unmute
        "$AMIXER" -c PCH sset 'Front' 0 mute
        "$AMIXER" -c PCH sset 'Surround' 0 mute

        wait_for_sink combined_usb_jack

        "$PACTL" set-default-sink combined_usb_jack
        "$PACTL" set-sink-mute combined_usb_jack 0
        "$PACTL" set-sink-volume combined_usb_jack 70%
        ;;

      music | surround)
        echo "Enabling Surround 4.0 (music)..."
        activate_surround ${profiles.music.nodeName}
        ;;

      cine)
        echo "Enabling Surround 4.0 (cine)..."
        activate_surround ${profiles.cine.nodeName}
        ;;

      *)
        echo "Unknown mode: $1"
        echo "Options: usb-jack | music | cine"
        exit 2
        ;;
    esac

    echo
    echo "========== MODE ENABLED =========="
    "$PACTL" info | "$GREP" 'Default Sink:'
    "$AMIXER" -c PCH sget 'Headphone'
    "$AMIXER" -c PCH sget 'Front'
    "$AMIXER" -c PCH sget 'Surround'
  '';
in {
  inherit realtekMixerSetup realtekAudioMode;
}
