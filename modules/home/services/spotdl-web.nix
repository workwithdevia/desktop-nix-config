# On-demand spotDL web interface. It is deliberately not wanted by any target.
{
  config,
  lib,
  pkgs,
  ...
}: let
  home = config.home.homeDirectory;
  musicDir = "${home}/Music";
  outputTemplate = "${musicDir}/{album-artist}/{album}/{disc-number}-{track-number} {title}.{output-ext}";
  spotdlWebPkg = pkgs.writeShellApplication {
    name = "spotdl-web";
    runtimeInputs = with pkgs; [
      spotdl
      ffmpeg
      deno
      yt-dlp
      coreutils
    ];
    text = ''
      spotdl web \
        --host 127.0.0.1 \
        --port 8800 \
        --keep-alive \
        --web-use-output-dir \
        --format mp3 \
        --bitrate auto \
        --overwrite skip \
        --max-filename-length 180 \
        --print-errors \
        --output "${outputTemplate}" &
      web_pid=$!

      cleanup() {
        kill "$web_pid" 2>/dev/null || true
        wait "$web_pid" 2>/dev/null || true
      }
      trap cleanup EXIT INT TERM

      wait "$web_pid"
    '';
  };
in {
  systemd.user.services.spotdl-web = {
    Unit = {
      Description = "On-demand spotDL Web Interface";
      After = ["network-online.target"];
      Wants = ["network-online.target"];
    };

    Service = {
      Type = "simple";
      Environment = [
        "HOME=${home}"
        "XDG_CONFIG_HOME=${home}/.config"
      ];
      WorkingDirectory = musicDir;
      ExecStartPre = [
        "${pkgs.coreutils}/bin/mkdir -p ${musicDir}"
        "${pkgs.coreutils}/bin/mkdir -p ${home}/.config/spotdl ${home}/.spotdl"
      ];
      ExecStart = "${spotdlWebPkg}/bin/spotdl-web";
      Restart = "on-failure";
      RestartSec = "5s";
      TimeoutStopSec = "30s";
      KillSignal = "SIGTERM";
    };

    # Explicitly keep the unit out of default.target and graphical-session.target.
    Install.WantedBy = lib.mkForce [];
  };
}
