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

  # niri arranca Xwayland a través de xwayland-satellite.
  environment.systemPackages = [pkgs.xwayland-satellite];

  # gnome-keyring no debe imponer su agente SSH sobre el del escritorio.
  services.gnome.gcr-ssh-agent.enable = false;

  # niri-session carga el perfil de login; no se toca el agente reenviado por SSH.
  environment.extraInit = lib.mkAfter ''
    if [ -z "''${SSH_CONNECTION:-}" ] && [ -n "''${XDG_RUNTIME_DIR:-}" ]; then
      export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/${config.my.desktop.sshAgentSocket}"
    fi
  '';
}
