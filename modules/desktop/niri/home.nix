# Translates hosts/<host>/host.toml (displays, keyboard) to niri.
{
  config,
  hostMetadata,
  lib,
  ...
}: let
  inherit (hostMetadata) displays keyboard;
  inherit (displays) mirror outputs;
  quote = builtins.toJSON;
  optional = lib.optionalString;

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
    Ctrl+Shift+${key} { move-column-to-workspace ${workspaceRef n}; }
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
    Ctrl+Shift+F { toggle-window-floating; }
    Ctrl+R { switch-preset-column-width; }
    Ctrl+Tab { focus-workspace-previous; }
    ${workspaceBinds}${mirrorBinds}'';

  xdg.configFile."niri/config.kdl".text = ''
    // ${displays.comment}
    spawn-at-startup "sh" "-c" "systemctl --user unset-environment SWAYSOCK HYPRLAND_INSTANCE_SIGNATURE MANGO_INSTANCE_SIGNATURE; dbus-update-activation-environment --systemd WAYLAND_DISPLAY NIRI_SOCKET SSH_AUTH_SOCK XDG_CURRENT_DESKTOP=niri"
    input {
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

    ${lib.concatMapStrings outputBlock outputs}
    ${lib.concatMapStrings workspaceBlocks outputs}
    binds {
    ${config.my.desktop.niri.binds}}
  '';
}
