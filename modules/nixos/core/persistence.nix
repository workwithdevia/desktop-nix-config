{
  hostMetadata,
  username,
  ...
}: {
  fileSystems."/home/${username}" = {
    device = "tmpfs";
    fsType = "tmpfs";
    neededForBoot = true;
    options = [
      "defaults"
      "size=${hostMetadata.homeTmpfsSize}"
      "mode=700"
      "uid=1000"
      "gid=100"
    ];
  };

  systemd.services."home-manager-${username}".unitConfig.RequiresMountsFor = [
    "/home/${username}/Documents"
    "/home/${username}/Music"
    "/home/${username}/Pictures"
    "/home/${username}/Videos"
    "/home/${username}/.megaCmd"
    "/home/${username}/.config/dms"
    "/home/${username}/.local/state/dms"
    "/home/${username}/.config/DankMaterialShell"
    "/home/${username}/.config/Bitwarden CLI"
    "/home/${username}/.local/share/keyrings"
    "/home/${username}/.local/state/qs-bitwarden-cli"
  ];

  environment.persistence."/persist" = {
    hideMounts = true;
    directories = [
      "/var/lib/nixos"
      "/etc/NetworkManager/system-connections"
      "/var/lib/bluetooth"
      "/var/log"
    ];
    users.${username} = {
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
        ".cache/p10k-workwithdevia"
        ".cache/zellij"
        ".cache/rclone-mega"
        ".local/share/zellij"
        ".local/share/wezterm"
        ".local/share/nvim"
        ".local/state/nvim"

        ".cache/dms"
        ".config/dms"
        ".local/state/dms"

        ".local/share/dankcal"
      ];
      files = [
        ".zsh_history"
      ];
    };
  };
}
