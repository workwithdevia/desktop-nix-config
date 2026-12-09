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
    "/home/${username}/.config/dms"
    "/home/${username}/.local/state/dms"
    "/home/${username}/.pi"
    "/home/${username}/.engram"
    "/home/${username}/.gentle-ai"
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
        "repos"
        "desktop-nix-config"

        ".ssh"
        ".gnupg"
        ".config/sops"
        ".local/share/keyrings"
        ".config/Bitwarden"
        ".config/glab-cli"

        ".config/chromium"
        ".local/share/vlc"

        ".local/share/nix"
        ".local/share/direnv"
        ".local/share/zoxide"
        ".npm"
        ".local/share/pi"
        ".pi"
        ".engram"
        ".gentle-ai"
        ".cache/gitstatus"
        ".cache/p10k-workwithdevia"

        ".cache/zellij"
        ".local/share/zellij"
        ".local/share/ghostty"
        ".local/share/nvim"
        ".local/state/nvim"

        ".cache/dms"
        ".config/dms"
        ".local/state/dms"

        ".cache/DankMaterialShell"
        ".local/state/DankMaterialShell"
        ".local/share/DankMaterialShell"
        ".local/share/dankcal"
      ];
      files = [
        ".zsh_history"
      ];
    };
  };
}
