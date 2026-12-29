# Device IDs come from [keyboard.remap] in host.toml.
{
  hostMetadata,
  lib,
  ...
}: let
  inherit (hostMetadata.keyboard) remap;
in {
  services.keyd = {
    enable = true;

    keyboards =
      lib.optionalAttrs (remap.navigationKeyboards != []) {
        default = {
          ids = remap.navigationKeyboards;

          settings = {
            main = {
              capslock = "overload(control, esc)";
              backspace = "noop";

              # Control keys
              leftcontrol = "noop";
              rightcontrol = "noop";

              # Navigation block
              insert = "noop";
              delete = "noop";
              home = "noop";
              end = "noop";
              pageup = "noop";
              pagedown = "noop";

              # Arrow keys
              left = "noop";
              right = "noop";
              up = "noop";
              down = "noop";

              # Function keys
              f1 = "noop";
              f2 = "noop";
              f3 = "noop";
              f4 = "noop";
              f5 = "noop";
              f6 = "noop";
              f7 = "noop";
              f8 = "noop";
              f9 = "noop";
              f10 = "noop";
              f11 = "noop";
              f12 = "noop";

              # Numpad block
              numlock = "noop";
              kp0 = "noop";
              kp1 = "noop";
              kp2 = "noop";
              kp3 = "noop";
              kp4 = "noop";
              kp5 = "noop";
              kp6 = "noop";
              kp7 = "noop";
              kp8 = "noop";
              kp9 = "noop";
              kpdot = "noop";
              kpenter = "noop";
              kpplus = "noop";
              kpminus = "noop";
              kpslash = "noop";
              kpasterisk = "noop";

              # Other keys
              escape = "noop";
            };

            control = {
              # Ctrl + Backspace -> Ctrl + Backspace
              backspace = "C-backspace";
            };

            alt = {
              h = "left";
              j = "down";
              k = "up";
              l = "right";
              i = "insert";
              d = "delete";
              o = "home";
              p = "end";
              n = "pagedown";
              m = "pageup";
            };
          };
        };
      }
      // lib.optionalAttrs (remap.superShortcutKeyboards != []) {
        keyboard-248a = {
          ids = remap.superShortcutKeyboards;
          settings = {
            main = {
              leftmeta = "overload(meta, C-d)";
              rightmeta = "overload(meta, C-d)";
            };
            # Meta layer (= Super): Windows + v -> AltGr + v
            meta = {
              v = "G-v";
            };
          };
        };
      };
  };
}
