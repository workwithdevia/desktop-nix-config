{
  config,
  pkgs,
  ...
}: {
  imports = [../common/ssh-agent.nix];

  # Electron/Chromium nativos en Wayland en todos los hosts con Sway.
  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  programs.sway = {
    enable = true;
    package = pkgs.swayfx;

    # Dankbar's SSH helper creates this socket under XDG_RUNTIME_DIR when the
    # Bitwarden vault is unlocked. Export the stable socket path before Sway
    # starts, then import it into D-Bus and the systemd user manager so GUI apps,
    # terminals and Git clients inherit the same SSH agent.
    extraSessionCommands = ''
      export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/${config.my.desktop.sshAgentSocket}"
      ${pkgs.dbus}/bin/dbus-update-activation-environment --systemd SSH_AUTH_SOCK
    '';
  };

  environment.pathsToLink = [
    "/share/applications"
    "/share/xdg-desktop-portal"
  ];
}
