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

  # The SwayFX theme stays the single source of gaps, radius, dim and shadow.
  theme = lib.splitString "\n" (builtins.readFile ../sway/config/config.d/theme);
  themeValue = key:
    lib.removePrefix "${key} "
    (lib.findFirst (lib.hasPrefix "${key} ") (throw "sway theme: missing ${key}") theme);
  opacity = 1.0 - builtins.fromJSON (themeValue "default_dim_inactive");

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
    key = toString (lib.mod n 10);
  in ''
    Ctrl+${key} { focus-workspace ${workspaceRef n}; }
    Ctrl+Shift+${key} { move-column-to-workspace ${workspaceRef n} focus=false; }
  '') (lib.range 1 10);

  mirrorBinds = optional (mirror != null) ''
    Ctrl+M { spawn-sh "pkill wl-mirror; sleep 0.2; wl-mirror --fullscreen-output ${mirror.target} --fullscreen ${mirror.source}"; }
    Ctrl+E { spawn "pkill" "wl-mirror"; }
  '';
in {
  my.desktop.niri.binds = lib.mkBefore ''
    Ctrl+Return { spawn "ghostty"; }
    Mod5+Q { close-window; }

    Ctrl+Left { focus-column-left; }
    Ctrl+Down { focus-window-down; }
    Ctrl+Up { focus-window-up; }
    Ctrl+Right { focus-column-right; }
    Ctrl+Shift+H { move-column-left; }
    Ctrl+Shift+J { move-window-down; }
    Ctrl+Shift+K { move-window-up; }
    Ctrl+Shift+L { move-column-right; }

    Ctrl+F { fullscreen-window; }
    Ctrl+Shift+F { spawn "${floatingToggle}"; }
    Ctrl+R { switch-preset-column-width; }
    Mod5+F { maximize-column; }
    Mod5+B { toggle-column-tabbed-display; }
    Mod5+S { consume-or-expel-window-left; }
    Ctrl+Mod5+R { spawn "niri" "msg" "action" "load-config-file"; }
    Ctrl+Tab { focus-workspace-previous; }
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
        // Stock niri scrolling: the next column peeks in the remaining width.
        center-focused-column "never"
        default-column-width { proportion ${width}; }
        preset-column-widths {
            proportion 0.33333
            proportion 0.5
            proportion 0.66667
            proportion ${width}
        }
        focus-ring {
            off
        }
        border {
            off
        }
        shadow {
            on
            softness ${themeValue "shadow_blur_radius"}
            color "${themeValue "shadow_color"}"
        }
    }

    // SwayFX has no window animations.
    animations {
        off
    }

    blur {
        passes ${themeValue "blur_passes"}
    }

    window-rule {
        geometry-corner-radius ${themeValue "corner_radius"}
        clip-to-geometry true
        background-effect {
            blur true
        }
    }

    // Closest equivalent of default_dim_inactive.
    window-rule {
        match is-focused=false
        opacity ${toString opacity}
    }

    window-rule {
        match app-id="^btop-float$"
        open-fullscreen true
    }

    ${lib.concatMapStrings outputBlock outputs}
    ${lib.concatMapStrings workspaceBlocks outputs}
    binds {
    ${config.my.desktop.niri.binds}}
  '';
}
