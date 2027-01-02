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

  programs.niri = {
    enable = true;
    useNautilus = false;
  };

  # niri starts Xwayland through xwayland-satellite.
  environment.systemPackages = [pkgs.xwayland-satellite];

  # gnome-keyring must not override the desktop SSH agent with its own.
  services.gnome.gcr-ssh-agent.enable = false;

  # niri-session loads the login profile; an agent forwarded over SSH is left alone.
  environment.extraInit = lib.mkAfter (lib.optionalString (config.my.desktop.sshAgentSocket != null) ''
    if [ -z "''${SSH_CONNECTION:-}" ] && [ -n "''${XDG_RUNTIME_DIR:-}" ]; then
      export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/${config.my.desktop.sshAgentSocket}"
    fi
  '');
}
