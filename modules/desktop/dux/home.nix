{
  config,
  hostMetadata,
  lib,
  pkgs,
  ...
}: let
  cfg = config.my.desktop.dux;
  supportMode = hostMetadata.desktop.shell == "gpui";
  visualEffects = hostMetadata.desktop.visualProfile == "effects";
  windowRadius = config.my.desktop.appearance.windowRadius;
  bitwardenSshAgentEnabled = config.my.sopsIdentity.enableBitwardenAgent;
  enabledPlugins = cfg.plugins;
  bitwardenSshAgentJson =
    if bitwardenSshAgentEnabled
    then "true"
    else "false";
  enabledPluginsJson = builtins.toJSON enabledPlugins;

  baseSettings = builtins.fromJSON (builtins.readFile ./config/settings.json);
  basePluginSettings = builtins.fromJSON (builtins.readFile ./config/plugins_settings.json);
  pluginSettings = lib.filterAttrs (name: _: builtins.elem name enabledPlugins) basePluginSettings;
  baseSession = builtins.fromJSON (builtins.readFile ./config/session.json);
  pluginWidgetIds = ["bitwarden" "dockerManager"];
  filterPluginWidgets = widgets:
    lib.filter (
      widget: let
        id = widget.id or "";
      in
        !(builtins.elem id pluginWidgetIds) || builtins.elem id enabledPlugins
    )
    widgets;
  filterPluginWidgetsFromBar = bar:
    bar
    // lib.genAttrs ["leftWidgets" "centerWidgets" "rightWidgets"] (
      name: filterPluginWidgets (bar.${name} or [])
    );
  baseBars = map filterPluginWidgetsFromBar (baseSettings.barConfigs or []);
  baseBarsWithBattery = map (bar:
    bar // {rightWidgets = setEnabled "battery" cfg.battery (bar.rightWidgets or []);})
  baseBars;
  sessionSeed = pkgs.writeText "dms-session-seed.json" (
    builtins.toJSON (
      baseSession
      // lib.optionalAttrs cfg.lightMode {isLightMode = true;}
    )
  );

  setEnabled = id: value:
    map (widget:
      if (widget.id or "") == id
      then widget // {enabled = value;}
      else widget);

  appearanceSettings = {
    radiusMode = "fixed";
    fixedRadius = windowRadius;
    blurEnabled = visualEffects;
    blurBorderEnabled = visualEffects;
    frameBlurEnabled = visualEffects;
    popoutElevationEnabled = visualEffects;
    m3ElevationEnabled = visualEffects;
    modalElevationEnabled = visualEffects;
    barElevationEnabled = visualEffects;
    notificationPopupShadowEnabled = visualEffects;
    animationDuration =
      if visualEffects
      then 250
      else 0;
    reduceMotion = !visualEffects;
  };
  customSettings =
    supportMode
    || cfg.theme != null
    || cfg.lightMode
    || pluginSettings != basePluginSettings
    || baseBarsWithBattery != (baseSettings.barConfigs or [])
    || appearanceSettings != builtins.intersectAttrs appearanceSettings baseSettings;
  settingsBase =
    baseSettings
    // {
      barConfigs = baseBarsWithBattery;
    }
    // lib.optionalAttrs (cfg.theme != null) {currentThemeName = cfg.theme;}
    // lib.optionalAttrs cfg.lightMode {
      syncModeWithPortal = false;
      controlCenterWidgets = setEnabled "darkMode" false (baseSettings.controlCenterWidgets or []);
    }
    // lib.optionalAttrs supportMode {
      barConfigs = map (bar:
        bar
        // {
          enabled = false;
          visible = false;
        })
      baseBars;
      dockConfigs = map (dock: dock // {enabled = false;}) (baseSettings.dockConfigs or []);
      osdVolumeEnabled = false;
      osdMediaVolumeEnabled = false;
      osdMediaPlaybackEnabled = false;
      osdBrightnessEnabled = false;
      notificationOverlayEnabled = false;
    }
    // appearanceSettings;
  settings =
    settingsBase
    // {
      barConfigs = map filterPluginWidgetsFromBar (settingsBase.barConfigs or []);
    };

  hostPlugins = lib.unique (
    lib.concatMap
    (name: hostMetadata.userSettings.${name}.desktop.dux.plugins)
    hostMetadata.users
  );
  missingHostPlugins = lib.subtractLists enabledPlugins hostPlugins;

  cheatsheetDir = ./config/cheatsheets;
  # Each <app>.json in config/cheatsheets is linked on its own into ~/.config/dms/cheatsheets.
  cheatsheets =
    lib.filterAttrs
    (name: type: type == "regular" && lib.hasSuffix ".json" name)
    (builtins.readDir cheatsheetDir);
in {
  imports = [../common/ssh-agent.nix];

  config = {
    assertions = [
      {
        assertion = missingHostPlugins == [];
        message = "Dux plugins requested by this user are unavailable from host userSettings.";
      }
      {
        assertion = bitwardenSshAgentEnabled == builtins.elem "bitwarden" enabledPlugins;
        message = "The Dux Bitwarden plugin and sops.enableBitwardenAgent must be enabled together.";
      }
    ];

    my.desktop.sshAgentSocket = lib.mkIf bitwardenSshAgentEnabled "qs-bitwarden-cli/ssh-agent.sock";

    home = {
      file =
        {
          # Dux Shell configuration
          ".config/dms/settings.json" = {
            source =
              if customSettings
              then pkgs.writeText "dms-settings-laptop.json" (builtins.toJSON settings)
              else ./config/settings.json;
            force = customSettings;
          };
          ".config/dms/plugin_settings.json".source =
            if pluginSettings == basePluginSettings
            then ./config/plugins_settings.json
            else pkgs.writeText "dms-plugin-settings.json" (builtins.toJSON pluginSettings);
          ".config/dms/plugin_settings.json".force = true;
        }
        // lib.mapAttrs'
        (name: _:
          lib.nameValuePair ".config/dms/cheatsheets/${name}" {
            source = cheatsheetDir + "/${name}";
          })
        cheatsheets;

      # DMS updates session.json at runtime; keep the persistent state writable
      # instead of linking it to an immutable Nix store file.
      activation.initializeDmsSession = lib.hm.dag.entryAfter ["linkGeneration"] ''
        set -euo pipefail
        session="$HOME/.local/state/dms/session.json"
        seed=${lib.escapeShellArg (toString sessionSeed)}
        if [ -L "$session" ]; then
          if ! target="$(readlink -- "$session")"; then
            echo "Error: cannot read existing DMS session symlink: $session" >&2
            exit 1
          fi
          case "$target" in
            /nix/store/*-home-manager-files/.local/state/dms/session.json)
              (
                temporary="$(mktemp "$session.XXXXXX")"
                trap 'rm -f -- "$temporary"' EXIT
                install -m 0600 -- "$seed" "$temporary"
                mv -f -- "$temporary" "$session"
              )
              ;;
            *)
              echo "Error: refusing to replace non-store DMS session symlink: $session" >&2
              exit 1
              ;;
          esac
        elif [ ! -e "$session" ]; then
          [ -d "$(dirname "$session")" ] || {
            echo "Error: persistent DMS state directory is unavailable: $HOME/.local/state/dms" >&2
            exit 1
          }
          install -m 0600 -- "$seed" "$session"
        elif [ ! -w "$session" ]; then
          echo "Error: existing DMS session file is not writable; refusing to replace it: $session" >&2
          exit 1
        fi
      '';

      # Keep plugin settings writable for DMS while removing every unselected
      # plugin and enforcing the declared Bitwarden-agent access.
      activation.configureDuxPluginSettings = lib.hm.dag.entryAfter ["writeBoundary"] ''
        set -euo pipefail
        settings="$HOME/.config/dms/plugin_settings.json"
        settings_dir="$(dirname "$settings")"
        install -d -m 0700 "$settings_dir"
        temporary="$(mktemp "$settings.XXXXXX")"
        plugins='${enabledPluginsJson}'
        enabled='${bitwardenSshAgentJson}'
        if [ -s "$settings" ]; then
          ${pkgs.jq}/bin/jq --argjson plugins "$plugins" --argjson enabled "$enabled" '
            if ($plugins | index("bitwarden")) != null then
              .bitwarden = ((.bitwarden // {}) + { sshAgentEnabled: $enabled })
            else
              del(.bitwarden)
            end
            | if ($plugins | index("dockerManager")) != null then . else del(.dockerManager) end
            | if ($plugins | index("screenCaptureToolbar")) != null then . else del(.screenCaptureToolbar) end
          ' \
            "$settings" > "$temporary"
        else
          printf '{}\n' > "$temporary"
        fi
        chmod 0600 "$temporary"
        mv -f "$temporary" "$settings"
      '';
    };
  };
}
