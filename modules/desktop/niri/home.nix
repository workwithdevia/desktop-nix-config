# Translates hosts/<host>/host.toml (displays, keyboard) to niri.
{
  config,
  hostMetadata,
  lib,
  pkgs,
  ...
}: let
  inherit (hostMetadata) displays keyboard;
  inherit (displays) mirror outputs;
  quote = builtins.toJSON;
  optional = lib.optionalString;
  width = toString config.my.desktop.niri.columnWidth;
  windowRadius = toString config.my.desktop.appearance.windowRadius;
  visualEffects = hostMetadata.desktop.visualProfile == "effects";

  # The SwayFX theme remains the source for gaps, dimming and shadow styling.
  theme = lib.splitString "\n" (builtins.readFile ../sway/config/config.d/theme);
  themeValue = key:
    lib.removePrefix "${key} "
    (lib.findFirst (lib.hasPrefix "${key} ") (throw "sway theme: missing ${key}") theme);
  opacity =
    if visualEffects
    then 1.0 - builtins.fromJSON (themeValue "default_dim_inactive")
    else 1.0;
  animations =
    if visualEffects
    then ''
      animations {
          workspace-switch {
              spring damping-ratio=1.0 stiffness=1000 epsilon=0.0001
          }
          window-open {
              duration-ms 180
              curve "ease-out-expo"
          }
          window-close {
              duration-ms 150
              curve "ease-out-quad"
          }
          horizontal-view-movement {
              spring damping-ratio=1.0 stiffness=800 epsilon=0.0001
          }
          window-movement {
              spring damping-ratio=1.0 stiffness=800 epsilon=0.0001
          }
          window-resize {
              spring damping-ratio=1.0 stiffness=800 epsilon=0.0001
          }
      }
    ''
    else ''
      animations {
          off
      }
    '';

  # Ctrl+Shift+F in Sway: toggle floating, then 400x225 at 1500,800.
  floatingToggle = pkgs.writeShellScript "niri-toggle-floating" ''
    niri msg action toggle-window-floating
    if niri msg -j focused-window | ${lib.getExe pkgs.jq} -e '.is_floating' >/dev/null; then
      niri msg action set-window-width 400
      niri msg action set-window-height 225
      niri msg action move-floating-window -x 1500 -y 800
    fi
  '';

  outputBlock = o: ''
    output ${quote o.name} {
        mode "${toString o.width}x${toString o.height}"
        position x=${toString o.x} y=${toString o.y}
    ${optional o.focus "    focus-at-startup\n"}}
  '';

  workspaceNames = lib.concatMap (o: o.workspaces) outputs;
  workspaceKeys = ["Q" "W" "E" "R" "T" "A" "S" "D" "F" "G"];

  workspaceBlocks = o:
    lib.concatMapStrings (w: ''
      workspace "${toString w}" {
          open-on-output ${quote o.name}
      }
    '')
    o.workspaces;

  # Workspaces pinned to a monitor go by name; the rest, by index.
  workspaceRef = n:
    if builtins.elem n workspaceNames
    then ''"${toString n}"''
    else toString n;

  workspaceBinds = lib.concatMapStrings (n: let
    key = builtins.elemAt workspaceKeys (n - 1);
  in ''
    Ctrl+Alt+${key} { focus-workspace ${workspaceRef n}; }
    Ctrl+Alt+Shift+${key} { move-column-to-workspace ${workspaceRef n} focus=false; }
  '') (lib.range 1 10);

  mirrorBinds = optional (mirror != null) ''
    Ctrl+Alt+Y { spawn-sh "pkill wl-mirror; sleep 0.2; wl-mirror --fullscreen-output ${mirror.target} --fullscreen ${mirror.source}"; }
    Ctrl+Alt+Shift+Y { spawn "pkill" "wl-mirror"; }
  '';
  # Match Niri's active-window ring to the selected GPUI/Dux palette.
  focusPalette =
    if config.my.desktop.dux.theme == "pink"
    then
      if config.my.desktop.dux.lightMode
      then {
        active = "#c2185b";
        inactive = "#847375";
      }
      else {
        active = "#e91e63";
        inactive = "#9f8c8e";
      }
    else if config.my.desktop.dux.lightMode
    then {
      active = "#6750a4";
      inactive = "#7a757f";
    }
    else {
      active = "#d0bcff";
      inactive = "#948f99";
    };
in {
  my.desktop.niri.binds = lib.mkBefore ''
    Ctrl+Mod5+T { spawn "ghostty"; }
    Ctrl+Alt+X { close-window; }

    Ctrl+Shift+H { focus-column-left; }
    Ctrl+Shift+J { focus-window-down; }
    Ctrl+Shift+K { focus-window-up; }
    Ctrl+Shift+L { focus-column-right; }
    Ctrl+Mod5+Shift+H { move-column-left; }
    Ctrl+Mod5+Shift+J { move-window-down; }
    Ctrl+Mod5+Shift+K { move-window-up; }
    Ctrl+Mod5+Shift+L { move-column-right; }

    Ctrl+Alt+V { fullscreen-window; }
    Ctrl+Alt+Shift+V { spawn "${floatingToggle}"; }
    Ctrl+Alt+U { switch-preset-column-width; }
    Ctrl+Alt+Z { maximize-column; }
    Ctrl+Alt+B { toggle-column-tabbed-display; }
    Ctrl+Alt+C { consume-or-expel-window-left; }
    Ctrl+Alt+Shift+X { spawn "niri" "msg" "action" "load-config-file"; }
    Ctrl+Alt+Tab { focus-workspace-previous; }
    ${workspaceBinds}${mirrorBinds}'';

  xdg.configFile."niri/config.kdl".text = ''
    // ${displays.comment}
    spawn-at-startup "sh" "-c" "systemctl --user unset-environment SWAYSOCK HYPRLAND_INSTANCE_SIGNATURE MANGO_INSTANCE_SIGNATURE; dbus-update-activation-environment --systemd WAYLAND_DISPLAY NIRI_SOCKET SSH_AUTH_SOCK XDG_CURRENT_DESKTOP=niri"
    input {
        // Sway: floating_modifier Control.
        mod-key "Ctrl"
        keyboard {
            xkb {
                layout ${quote keyboard.layout}
    ${optional (keyboard.variant != "") "            variant ${quote keyboard.variant}\n"}${optional (keyboard.options != "") "            options ${quote keyboard.options}\n"}        }
    ${optional keyboard.numlock "        numlock\n"}    }
    ${optional config.my.desktop.touchpad.enable ''
      touchpad {
          tap
          tap-button-map "left-right-middle"
          click-method "clickfinger"
          scroll-method "two-finger"
          dwt
          drag true
      }
    ''}}

    prefer-no-csd

    hotkey-overlay {
        skip-at-startup
    }

    layout {
        gaps ${themeValue "gaps inner"}
        // Use Niri's native scrolling columns; neighboring columns can remain visible.
        center-focused-column "never"
        default-column-width { proportion ${width}; }
        preset-column-widths {
            proportion 0.33333
            proportion 0.5
            proportion 0.66667
            proportion ${width}
        }
        focus-ring {
            on
            width 2
            active-color "${focusPalette.active}"
            inactive-color "${focusPalette.inactive}"
        }
        border {
            off
        }
        shadow {
            ${optional visualEffects "on\n            "}softness ${themeValue "shadow_blur_radius"}
            color "${themeValue "shadow_color"}"
        }
    }

    ${animations}
    window-rule {
        geometry-corner-radius ${windowRadius}
        clip-to-geometry true
    }

    // Closest equivalent of default_dim_inactive.
    window-rule {
        match is-focused=false
        opacity ${toString opacity}
    }

    ${lib.concatMapStrings outputBlock outputs}
    ${lib.concatMapStrings workspaceBlocks outputs}
    binds {
    ${config.my.desktop.niri.binds}}
  '';
}
