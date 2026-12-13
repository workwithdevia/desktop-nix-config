# MEGAcmd: local, offline-capable, bidirectional synchronization with MEGA.
# The first login and sync registration are performed interactively per host.
{
  config,
  pkgs,
  ...
}: let
  home = config.home.homeDirectory;
in {
  home.packages = [pkgs.megacmd];

  # Keep the standard XDG locations on the local persistent filesystem.
  xdg.userDirs = {
    enable = true;
    createDirectories = true;
    documents = "${home}/Documents";
    music = "${home}/Music";
    pictures = "${home}/Pictures";
    videos = "${home}/Videos";
  };

  # MEGAcmd stores the authenticated session and sync registrations in ~/.megaCmd.
  # That directory is persisted by modules/nixos/core/persistence.nix.
  systemd.user.services.megacmd-server = {
    Unit = {
      Description = "MEGAcmd server for offline bidirectional MEGA sync";
    };

    Service = {
      Type = "simple";
      Environment = ["HOME=${home}"];
      UnsetEnvironment = ["LD_LIBRARY_PATH"];

      ExecStartPre = [
        "${pkgs.coreutils}/bin/mkdir -p ${home}/.megaCmd"
        "${pkgs.coreutils}/bin/chmod 700 ${home}/.megaCmd"
      ];

      ExecStart = "${pkgs.megacmd}/bin/mega-cmd-server";
      ExecStop = "${pkgs.megacmd}/bin/mega-quit";

      Restart = "on-failure";
      RestartSec = "5s";
      TimeoutStopSec = "30s";
    };

    Install.WantedBy = ["default.target"];
  };
}
