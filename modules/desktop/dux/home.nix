{
  config,
  isLaptop,
  lib,
  pkgs,
  ...
}: let
  cfg = config.my.desktop.dux;

  baseSettings = builtins.fromJSON (builtins.readFile ./config/settings.json);
  baseSession = builtins.fromJSON (builtins.readFile ./config/session.json);

  setEnabled = id: value:
    map (widget:
      if (widget.id or "") == id
      then widget // {enabled = value;}
      else widget);

  customSettings = cfg.theme != null || cfg.lightMode || cfg.battery;

  settings =
    baseSettings
    // lib.optionalAttrs (cfg.theme != null) {currentThemeName = cfg.theme;}
    // lib.optionalAttrs cfg.lightMode {
      syncModeWithPortal = false;
      controlCenterWidgets = setEnabled "darkMode" false (baseSettings.controlCenterWidgets or []);
    }
    // lib.optionalAttrs cfg.battery {
      barConfigs = map (bar: bar // {rightWidgets = setEnabled "battery" true (bar.rightWidgets or []);}) (baseSettings.barConfigs or []);
    };

  cheatsheetDir = ./config/cheatsheets;
  # Cada <app>.json de config/cheatsheets se enlaza solo en ~/.config/dms/cheatsheets.
  # El nombre del archivo debe coincidir con lo que imprime get_app.sh de Sway.
  cheatsheets =
    lib.filterAttrs
    (name: type: type == "regular" && lib.hasSuffix ".json" name)
    (builtins.readDir cheatsheetDir);
in {
  imports = [../common/ssh-agent.nix];

  options.my.desktop.dux = {
    theme = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Tema de Dux Shell; null conserva el de settings.json.";
    };
    lightMode = lib.mkEnableOption "el modo claro fijo en Dux Shell";
    battery = lib.mkOption {
      type = lib.types.bool;
      default = isLaptop;
      description = "Muestra el widget de batería.";
    };
  };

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
          ".config/dms/plugins_settings.json".source = ./config/plugins_settings.json;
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
