{
  pkgs,
  hostMetadata,
  ...
}: {
  programs.sway = {
    enable = true;
    package = pkgs.swayfx;

    # Dankbar's SSH helper creates this socket under XDG_RUNTIME_DIR when the
    # Bitwarden vault is unlocked. Export the stable socket path before Sway
    # starts, then import it into D-Bus and the systemd user manager so GUI apps,
    # terminals and Git clients inherit the same SSH agent.
    extraSessionCommands = ''
      export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/qs-bitwarden-cli/ssh-agent.sock"
      ${pkgs.dbus}/bin/dbus-update-activation-environment --systemd SSH_AUTH_SOCK
    '';
  };

  environment.pathsToLink = [
    "/share/applications"
    "/share/xdg-desktop-portal"
  ];

  services.displayManager.dux-greeter = {
    enable = true;
    configHome = "/home/${builtins.head hostMetadata.users}";
    compositor.name = "sway";
  };

  # Ensure correct permissions for the private Dux Greeter cache.
  systemd.tmpfiles.settings."10-dms-greeter-cache" = {
    "/var/lib/dms-greeter/.cache".d = {
      user = "dms-greeter";
      group = "dms-greeter";
      mode = "0700";
    };
  };

  programs.gpu-screen-recorder.enable = true;
}
