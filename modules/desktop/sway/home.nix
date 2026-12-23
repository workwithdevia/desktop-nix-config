# Traduce hosts/<host>/meta.nix (displays, keyboard) a Sway.
{
  config,
  hostMetadata,
  lib,
  ...
}: let
  inherit (hostMetadata) displays keyboard;
  inherit (displays) mirror outputs;

  commands =
    map (o: "output ${o.name} pos ${toString o.x} ${toString o.y} res ${toString o.width}x${toString o.height}") outputs
    ++ map (o: "focus ${o.name}") (builtins.filter (o: o.focus) outputs)
    ++ lib.concatMap (o: map (w: "workspace ${toString w} output ${o.name}") o.workspaces) outputs;

  xkbExtra =
    lib.optionalString (keyboard.variant != "") "\n    xkb_variant ${keyboard.variant}"
    + lib.optionalString (keyboard.options != "") "\n    xkb_options ${keyboard.options}";
in {
  xdg.configFile = {
    "sway/config.d/host-displays".text = ''
      # ${displays.comment}
      ${lib.concatStringsSep "\n" commands}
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

    "sway/config".text =
      builtins.replaceStrings
      ["@XKB_LAYOUT@" "@XKB_EXTRA@" "@XKB_NUMLOCK@"]
      [
        keyboard.layout
        xkbExtra
        (
          if keyboard.numlock
          then "enabled"
          else "disabled"
        )
      ]
      (builtins.readFile ./config/config);

    "sway/config.d/theme".source = ./config/config.d/theme;

    "sway/config.d/host-input" = lib.mkIf config.my.desktop.touchpad.enable {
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
