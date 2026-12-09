# Grabación de pantalla (plugin Screen Recorder de Dux Shell) y de micrófono (rec-mic).
# El home es tmpfs: el plugin se declara aquí en vez de clonarlo a mano.
{pkgs, ...}: let
  dmsCmd = "dms";

  screenRecorderPlugin = pkgs.fetchFromGitHub {
    owner = "arqueon";
    repo = "dms-screen-recorder";
    rev = "2778a261045b317df3f8b0f133ddea039e9d714a";
    hash = "sha256-kbTPLrmcrRlu+kz/sfxSWbHGWmpBVLf0vJwF/yREDfo=";
  };

  # Toggle de grabación de micrófono (solo audio). Primera vez: empieza; segunda: detiene.
  recMic = pkgs.writeShellApplication {
    name = "rec-mic";
    runtimeInputs = [pkgs.pipewire pkgs.libnotify pkgs.coreutils pkgs.gnugrep];
    text = ''
      state="''${XDG_RUNTIME_DIR:-/tmp}/rec-mic.pid"
      outdir="''${REC_MIC_DIR:-$HOME/Audio/Grabaciones}"

      is_recording() {
        [ -f "$state" ] || return 1
        pid="$(cat "$state")"
        [ -r "/proc/$pid/cmdline" ] || return 1
        case "$(tr '\0' ' ' <"/proc/$pid/cmdline")" in
          *pw-record*) return 0 ;;
        esac
        return 1
      }

      if is_recording; then
        kill -INT "$(cat "$state")"
        rm -f "$state"
        notify-send -a rec-mic -i audio-input-microphone "Micrófono" "Grabación guardada en $outdir"
        exit 0
      fi

      mkdir -p "$outdir"
      file="$outdir/mic-$(date +%Y-%m-%d_%H-%M-%S).flac"
      pw-record --rate 48000 --channels 1 "$file" >/dev/null 2>&1 &
      echo $! >"$state"
      notify-send -a rec-mic -i audio-input-microphone "Micrófono" "Grabando... (repite el atajo para detener)"
    '';
  };
in {
  home.packages = [recMic];

  # Plugin de la barra (el id del plugin es screenRecorder).
  xdg.configFile."DankMaterialShell/plugins/screenRecorder".source = screenRecorderPlugin;

  # Atajos. Se cargan desde ~/.config/sway/config.d/ (igual que host-displays).
  xdg.configFile."sway/config.d/recording".text = ''
    # Pantalla (plugin Screen Recorder)
    bindsym Mod4+Alt+r exec ${dmsCmd} ipc call screenRecorder toggleRecording
    bindsym Mod4+Alt+p exec ${dmsCmd} ipc call screenRecorder togglePause
    bindsym Mod4+Alt+a exec ${dmsCmd} ipc call screenRecorder cycleAudioMode
    # Micrófono (solo audio)
    bindsym Mod4+Alt+m exec rec-mic
  '';
}
