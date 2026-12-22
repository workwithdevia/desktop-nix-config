# Shared spotDL command using the MusicBrainz Picard default naming convention.
{
  config,
  pkgs,
  ...
}: let
  musicDir = "${config.home.homeDirectory}/Music";
  downloadPkg = pkgs.writeShellApplication {
    name = "download";
    runtimeInputs = with pkgs; [
      spotdl
      ffmpeg
      deno
      yt-dlp
      systemd
      coreutils
      findutils
      python3Packages.mutagen
    ];
    text = ''
      service_name="spotdl-web.service"
      music_dir="${musicDir}"

      usage() {
        cat <<'HELP'
      Usage:
        download <SPOTIFY_URL_OR_QUERY> [ALBUM_ARTIST]
        download start
        download stop
        download restart
        download status
        download logs [JOURNALCTL_OPTIONS]
        download normalize [--apply] ALBUM_DIRECTORY
        download normalize --all [--apply] MUSIC_DIRECTORY

      The web service is stopped and disabled by default.
      Start it manually with: download start
      Web interface: http://127.0.0.1:8800

      Picard-style filenames:
        Album Artist/Album/01 Track Title.mp3
        Album Artist/Album/1-01 Track Title.mp3
        Various Artists/Album/01 Track Artist - Track Title.mp3
      HELP
      }

      if [ "$#" -gt 0 ]; then
        case "$1" in
          start)
            shift
            [ "$#" -eq 0 ] || { usage >&2; exit 2; }
            systemctl --user start "$service_name"
            printf '%s\n' "spotDL Web started: http://127.0.0.1:8800"
            exit 0
            ;;
          stop)
            shift
            [ "$#" -eq 0 ] || { usage >&2; exit 2; }
            systemctl --user stop "$service_name"
            printf '%s\n' "spotDL Web stopped."
            exit 0
            ;;
          restart)
            shift
            [ "$#" -eq 0 ] || { usage >&2; exit 2; }
            systemctl --user restart "$service_name"
            printf '%s\n' "spotDL Web restarted: http://127.0.0.1:8800"
            exit 0
            ;;
          status)
            shift
            [ "$#" -eq 0 ] || { usage >&2; exit 2; }
            systemctl --user --no-pager status "$service_name"
            exit $?
            ;;
          logs)
            shift
            if [ "$#" -eq 0 ]; then
              set -- --lines=100
            fi
            exec journalctl --user --unit "$service_name" "$@"
            ;;
          -h|--help|help)
            usage
            exit 0
            ;;
        esac
      fi

      if [ "$#" -lt 1 ] || [ "$#" -gt 2 ]; then
        usage >&2
        exit 2
      fi

      url="$1"
      forced_artist="''${2:-}"
      [ -n "$url" ] || { usage >&2; exit 2; }

      if [ -n "$forced_artist" ]; then
        if [[ "$forced_artist" =~ ^[[:space:]]*$ || "$forced_artist" == */* || "$forced_artist" == *\\* || "$forced_artist" == "." || "$forced_artist" == ".." ]]; then
          printf '%s\n' "ERROR: ALBUM_ARTIST must be a non-empty directory name." >&2
          exit 2
        fi
        output="${musicDir}/$forced_artist/{album}/{disc-number}-{track-number} {title}.{output-ext}"
      else
        output="${musicDir}/{album-artist}/{album}/{disc-number}-{track-number} {title}.{output-ext}"
      fi

      mkdir -p "$music_dir"
      download_started_at="$(date +%s)"
      download_log="$(mktemp "''${TMPDIR:-/tmp}/spotdl-download.XXXXXX")"
      trap 'rm -f "$download_log"' EXIT
      normalization_blocked=0

      # Keep the full output for reliable detection while showing progress live.
      if spotdl download "$url" \
        --format mp3 \
        --bitrate auto \
        --overwrite skip \
        --max-filename-length 180 \
        --print-errors \
        --output "$output" 2>&1 | tee "$download_log"
      then
        download_status=0
      else
        download_status=$?
      fi

      # spotDL can return success even when Spotify metadata reinitialization failed.
      # In that case the album metadata may be incomplete: never rename any files.
      if grep -Fq 'Error occurred while reinitializing song' "$download_log" \
        || grep -Fq "TypeError: 'NoneType' object is not subscriptable" "$download_log"; then
        normalization_blocked=1
        printf '%s\n' \
          'WARNING: Spotify metadata reinitialization failed for at least one track.' \
          'Skipping all filename and album-directory renames for this download.' \
          'Downloaded audio files have been kept unchanged.' >&2
      fi

      if [ -n "$forced_artist" ] && [ -d "$music_dir/$forced_artist" ]; then
        find "$music_dir/$forced_artist" -type f -iname '*.mp3' -newermt "@$download_started_at" \
          -exec mid3v2 "--TPE2=$forced_artist" {} +
      fi

      rm -f "$download_log"
      trap - EXIT

      # Mark an incomplete metadata result as unsuccessful even if spotDL exited 0.
      if [ "$normalization_blocked" -eq 1 ] && [ "$download_status" -eq 0 ]; then
        exit 1
      fi
      exit "$download_status"
    '';
  };
in {
  home.packages = [
    pkgs.spotdl
    pkgs.ffmpeg
    pkgs.deno
    pkgs.yt-dlp
    pkgs.flac
    pkgs.cuetools
    pkgs.shntool
    downloadPkg
  ];
}
