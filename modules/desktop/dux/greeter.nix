{
  hostMetadata,
  inputs,
  lib,
  pkgs,
  ...
}: let
  compositors = hostMetadata.desktop.compositors;
  multipleCompositors = builtins.length compositors > 1;
  selectedCompositor = builtins.head compositors;
in {
  imports = [inputs.dux-greeter.nixosModules.default];

  programs.dms-greeter = lib.mkIf (!multipleCompositors) {
    enable = true;
    compositor.name = selectedCompositor;
    configHome = "/home/${hostMetadata.primaryUser}";
  };

  # The greeter must own its whole state directory, hidden folders included:
  # upstream's preStart only runs chown on "*", which skips .cache.
  systemd.services.greetd.preStart = lib.mkIf (!multipleCompositors) (lib.mkAfter ''
    chown -R greeter: /var/lib/dms-greeter
  '');

  services.greetd = lib.mkIf multipleCompositors {
    enable = true;
    useTextGreeter = true;
    settings.default_session = {
      user = "greeter";
      command = "${pkgs.tuigreet}/bin/tuigreet --time --remember --remember-session --sessions /run/current-system/sw/share/wayland-sessions --cmd ${
        if selectedCompositor == "niri"
        then "niri-session"
        else selectedCompositor
      }";
    };
  };
}
