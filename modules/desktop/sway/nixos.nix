{
  config,
  lib,
  pkgs,
  ...
}: {
  imports = [
    ../common/ssh-agent.nix
    ../common/wayland.nix
  ];

  programs.sway = {
    enable = true;
    package = pkgs.swayfx;

    # Dankbar's SSH helper creates this socket under XDG_RUNTIME_DIR when the
    # Bitwarden vault is unlocked. Export the stable socket path before Sway
    # starts, then import it into D-Bus and the systemd user manager so GUI apps,
    # terminals and Git clients inherit the same SSH agent.
    extraSessionCommands = lib.optionalString (config.my.desktop.sshAgentSocket != null) ''
      export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/${config.my.desktop.sshAgentSocket}"
      ${pkgs.dbus}/bin/dbus-update-activation-environment --systemd SSH_AUTH_SOCK
    '';
  };
}
