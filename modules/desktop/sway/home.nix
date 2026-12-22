{
  hostMetadata,
  isLaptop,
  lib,
  ...
}: let
  inherit (hostMetadata) displays;
  mirror = displays.mirror or null;
in {
  xdg.configFile = {
    "sway/config.d/host-displays".text = ''
      # ${displays.comment}
      ${lib.concatStringsSep "\n" displays.commands}
    '';

    # Las composiciones añaden sus atajos con lib.mkAfter.
    "sway/config.d/keymaps".text = lib.mkMerge [
      (builtins.readFile ./keymaps)
      (lib.mkIf (mirror != null) ''

        # Modo espejo (meta.nix: displays.mirror)
        bindsym $mod+m exec \
            pkill wl-mirror; \
            sleep 0.2; \
            wl-present mirror ${mirror.source} --fullscreen-output ${mirror.target} --fullscreen

        # Modo normal
        bindsym $mod+e exec pkill wl-mirror;
      '')
    ];

    sway = {
      source = ./config;
      recursive = true;
    };

    "sway/config.d/host-input" = lib.mkIf isLaptop {
      text = ''
        input type:touchpad {
          tap enabled
          tap_button_map lrm
          click_method clickfinger
          clickfinger_button_map lrm
          scroll_method two_finger
          natural_scroll disabled
          dwt enabled
          drag enabled
        }
      '';
    };

    # Arranca las entradas XDG autostart con la sesión de Sway.
    "systemd/user/sway-session.target.d/50-xdg-autostart.conf".text = ''
      [Unit]
      Wants=xdg-desktop-autostart.target
    '';
  };
}
