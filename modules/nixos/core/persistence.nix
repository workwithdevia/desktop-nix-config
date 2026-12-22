{
  config,
  hostMetadata,
  lib,
  ...
}: let
  inherit (hostMetadata) users;

  forEachUser = f: lib.genAttrs users f;

  userPersistence = name: {
    directories = [
      "Documents"
      "Music"
      "Pictures"
      "Videos"
      ".megaCmd"
      "repos"
      "desktop-nix-config"
      ".ssh"
      ".gnupg"
      ".config/sops"
      ".config/spotdl"
      ".spotdl"
      ".local/share/keyrings"
      ".config/Bitwarden"
      ".config/Bitwarden CLI"
      ".config/glab-cli"

      # Bitwarden Dankbar / official `bw` CLI state.
      ".local/share/qs-bitwarden-cli"
      ".local/state/qs-bitwarden-cli"

      ".config/chromium"
      ".local/share/vlc"

      ".local/share/nix"
      ".local/share/direnv"
      ".local/share/zoxide"
      ".npm"
      ".local/share/goose"
      ".cache/gitstatus"
      ".cache/p10k-${name}"
      ".cache/zellij"
      ".cache/rclone-mega"
      ".local/share/zellij"
      ".local/share/wezterm"
      ".local/share/nvim"
      ".local/state/nvim"
      ".local/share/zed"

      ".cache/dms"
      ".config/dms"
      ".config/dconf"
      ".local/state/dms"

      ".local/share/dankcal"
      ".local/share/mpd"
    ];
    files = [
      ".zsh_history"
    ];
  };

  # Rutas que deben estar montadas antes de activar Home Manager.
  requiredMounts = [
    "Documents"
    "Music"
    ".config/spotdl"
    ".spotdl"
    "Pictures"
    "Videos"
    ".megaCmd"
    ".config/dms"
    ".config/dconf"
    ".local/state/dms"
    ".config/Bitwarden CLI"
    ".local/share/keyrings"
    ".local/state/qs-bitwarden-cli"
    ".local/share/mpd"
  ];
in {
  fileSystems = lib.listToAttrs (map (name:
      lib.nameValuePair "/home/${name}" {
        device = "tmpfs";
        fsType = "tmpfs";
        neededForBoot = true;
        options = [
          "defaults"
          "size=${hostMetadata.homeTmpfsSize}"
          "mode=700"
          "uid=${toString config.users.users.${name}.uid}"
          "gid=100"
        ];
      })
    users);

  systemd.services = lib.listToAttrs (map (name:
      lib.nameValuePair "home-manager-${name}" {
        unitConfig.RequiresMountsFor =
          map (path: "/home/${name}/${path}") requiredMounts;
      })
    users);

  environment.persistence."/persist" = {
    hideMounts = true;
    directories = [
      "/var/lib/nixos"
      "/etc/NetworkManager/system-connections"
      "/var/lib/bluetooth"
      "/var/log"
    ];
    users = forEachUser userPersistence;
  };
}
