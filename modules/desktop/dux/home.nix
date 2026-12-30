{
  config,
  hostMetadata,
  lib,
  pkgs,
  ...
}: let
  cfg = config.my.desktop.dux;
  supportMode = hostMetadata.desktop.shell == "gpui";

  baseSettings = builtins.fromJSON (builtins.readFile ./config/settings.json);
  baseSession = builtins.fromJSON (builtins.readFile ./config/session.json);

  setEnabled = id: value:
    map (widget:
      if (widget.id or "") == id
      then widget // {enabled = value;}
      else widget);

  customSettings = supportMode || cfg.theme != null || cfg.lightMode || cfg.battery;

  settings =
    baseSettings
    // lib.optionalAttrs (cfg.theme != null) {currentThemeName = cfg.theme;}
    // lib.optionalAttrs cfg.lightMode {
      syncModeWithPortal = false;
      controlCenterWidgets = setEnabled "darkMode" false (baseSettings.controlCenterWidgets or []);
    }
    // lib.optionalAttrs cfg.battery {
      barConfigs = map (bar: bar // {rightWidgets = setEnabled "battery" true (bar.rightWidgets or []);}) (baseSettings.barConfigs or []);
    }
    // lib.optionalAttrs supportMode {
      barConfigs = map (bar:
        bar
        // {
          enabled = false;
          visible = false;
        }) (baseSettings.barConfigs or []);
      dockConfigs = map (dock: dock // {enabled = false;}) (baseSettings.dockConfigs or []);
      osdVolumeEnabled = false;
      osdMediaVolumeEnabled = false;
      osdMediaPlaybackEnabled = false;
      osdBrightnessEnabled = false;
      notificationOverlayEnabled = false;
    };

  cheatsheetDir = ./config/cheatsheets;
  # Each <app>.json in config/cheatsheets is linked on its own into ~/.config/dms/cheatsheets.
  # The file name must match what the Sway get_app.sh prints.
  cheatsheets =
    lib.filterAttrs
    (name: type: type == "regular" && lib.hasSuffix ".json" name)
    (builtins.readDir cheatsheetDir);
in {
  imports = [../common/ssh-agent.nix];

  config = {
    my.desktop.sshAgentSocket = "qs-bitwarden-cli/ssh-agent.sock";

    home = {
      file =
        {
          # Dux Shell configuration
          ".local/state/dms/session.json" = {
            source =
              if cfg.lightMode
              then pkgs.writeText "dms-session-laptop.json" (builtins.toJSON (baseSession // {isLightMode = true;}))
              else ./config/session.json;
            force = cfg.lightMode;
          };
          ".config/dms/settings.json" = {
            source =
              if customSettings
              then pkgs.writeText "dms-settings-laptop.json" (builtins.toJSON settings)
              else ./config/settings.json;
            force = customSettings;
          };
          ".config/dms/plugin_settings.json".source = ./config/plugins_settings.json;
          ".config/dms/plugin_settings.json".force = true;
        }
        // lib.mapAttrs'
        (name: _:
          lib.nameValuePair ".config/dms/cheatsheets/${name}" {
            source = cheatsheetDir + "/${name}";
          })
        cheatsheets;

      # Treat the SSH-agent preference as declarative state. This merges only the
      # Bitwarden setting and preserves every other DMS plugin preference. It is
      # re-applied on Home Manager activation, so a previous persisted `false`
      # cannot silently leave the SSH agent disabled after deployment.
      activation.enableBitwardenDankbarSshAgent = lib.hm.dag.entryAfter ["writeBoundary"] ''
        set -euo pipefail

        settings="$HOME/.config/dms/plugin_settings.json"
        settings_dir="$(dirname "$settings")"
        install -d -m 0700 "$settings_dir"
        temporary="$(mktemp "$settings.XXXXXX")"

        if [ -s "$settings" ]; then
          ${pkgs.jq}/bin/jq '.bitwarden = ((.bitwarden // {}) + { sshAgentEnabled: true })' \
            "$settings" > "$temporary"
        else
          printf '%s\n' '{"bitwarden":{"sshAgentEnabled":true}}' > "$temporary"
        fi

        chmod 0600 "$temporary"
        mv -f "$temporary" "$settings"
      '';
    };
  };
}
