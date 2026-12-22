{
  config,
  lib,
  pkgs,
  ...
}: {
  assertions = [
    {
      assertion = lib.versionAtLeast pkgs.mpd.version "0.24";
      message = "Euphonica requires MPD 0.24 or newer.";
    }
  ];

  # ============================================================
  # EUPHONICA
  # ============================================================

  home.packages = [
    pkgs.euphonica
    pkgs.mpc
  ];

  # ============================================================
  # MUSIC PLAYER DAEMON
  # ============================================================

  services.mpd = {
    enable = true;
    package = pkgs.mpd;

    musicDirectory = "${config.home.homeDirectory}/Music";

    playlistDirectory = "${config.home.homeDirectory}/Music";

    dataDir = "${config.xdg.dataHome}/mpd";

    network = {
      listenAddress = "127.0.0.1";
      port = 6600;
      startWhenNeeded = false;
    };
  };

  # ============================================================
  # MPRIS
  # ============================================================

  services.mpd-mpris = {
    enable = true;
  };
}
