{
  config,
  hostMetadata,
  lib,
  ...
}: let
  inherit (hostMetadata) users;
  cfg = config.my.persistence;

  forEachUser = f: lib.genAttrs users f;

  userPersistence = name: {
    directories =
      [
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
        ".config/Bitwarden"
        ".config/glab-cli"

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

        ".config/dconf"

        ".local/share/mpd"
      ]
      ++ cfg.directories;
    files = [".zsh_history"] ++ cfg.files;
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
    ".config/dconf"
    ".local/share/mpd"
  ];
in {
  # Cada componente declara aquí lo suyo, relativo a $HOME.
  options.my.persistence = lib.genAttrs ["directories" "files" "requiredMounts"] (name:
    lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      description = "Persistencia de usuario (${name}) aportada por componentes.";
    });

  config = {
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
            map (path: "/home/${name}/${path}") (requiredMounts ++ cfg.requiredMounts);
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
  };
}
