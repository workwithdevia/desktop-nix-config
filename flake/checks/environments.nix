# Environment selection, keyboard-compatible Niri shortcuts and config validation.
{
  pkgs,
  lib,
  nixosConfigurations,
  validate,
  declarations,
  hostMetadata,
  mkHost,
  discover,
}: let
  name = builtins.head (builtins.attrNames hostMetadata);
  raw = builtins.fromTOML (builtins.readFile (declarations + "/hosts/${name}/host.toml"));
  base = removeAttrs raw ["desktop" "environments" "defaultEnvironment"];

  accepts = input: (builtins.tryEval (builtins.deepSeq (validate name input) true)).success;
  require = condition: message: condition || throw "environments: ${message}";

  wronglyAccepted = builtins.attrNames (lib.filterAttrs (_: accepts) {
    "empty list" = base // {environments = [];};
    "not a list" = base // {environments = "sway-dux";};
    "unknown name" = base // {environments = ["sway-foo"];};
    "duplicates" = base // {environments = ["sway-dux" "sway-dux"];};
    "default outside the list" =
      base
      // {
        environments = ["sway-dux"];
        defaultEnvironment = "niri-dux";
      };
    "several without default" = base // {environments = ["sway-dux" "niri-dux"];};
    "mixed shells" =
      base
      // {
        environments = ["sway-dux" "niri-gpui"];
        defaultEnvironment = "sway-dux";
      };
    "both forms" =
      base
      // {
        environments = ["sway-dux"];
        desktop.compositors = ["sway"];
      };
  });

  single = environment: (validate name (base // {environments = [environment];})).desktop;
  several = validate name (base
    // {
      environments = ["sway-dux" "niri-dux"];
      defaultEnvironment = "niri-dux";
    });

  # One evaluated host per environment, without work-profile specialisations.
  homeOf = environment: let
    metadata = validate name (base // {environments = [environment];});
    host = (mkHost name metadata).extendModules {
      modules = [{specialisation = lib.mkForce {};}];
    };
  in
    host.config.home-manager.users.${metadata.primaryUser};

  fileText = home: path: home.xdg.configFile.${path}.text;

  # Modifier order is not meaningful when comparing shortcut declarations.
  normalise = key:
    lib.concatStringsSep "+" (lib.sort builtins.lessThan
      (lib.splitString "+" (lib.toLower (builtins.replaceStrings ["$mod"] ["Ctrl"] key))));
  keysOf = pattern: text:
    map (m: normalise (builtins.head m)) (builtins.filter (m: m != null)
      (map (builtins.match pattern) (lib.splitString "\n" text)));

  niriHome = homeOf "niri-dux";
  niriConfig = fileText niriHome "niri/config.kdl";
  # Action binds are single-line KDL nodes with semicolon-terminated actions.
  niriKeys = keysOf " *([A-Za-z0-9_+]+) \\{.*;.*" niriConfig;
  workspaceKeys = ["Q" "W" "E" "R" "T" "A" "S" "D" "F" "G"];
  requiredNiriKeys = map normalise (
    [
      "Ctrl+Mod5+T"
      "Ctrl+Alt+X"
      "Ctrl+Shift+H"
      "Ctrl+Shift+J"
      "Ctrl+Shift+K"
      "Ctrl+Shift+L"
      "Ctrl+Mod5+Shift+H"
      "Ctrl+Mod5+Shift+J"
      "Ctrl+Mod5+Shift+K"
      "Ctrl+Mod5+Shift+L"
      "Ctrl+Alt+V"
      "Ctrl+Alt+Shift+V"
      "Ctrl+Alt+U"
      "Ctrl+Alt+Z"
      "Ctrl+Alt+B"
      "Ctrl+Alt+C"
      "Ctrl+Alt+Shift+X"
      "Ctrl+Alt+Tab"
      "Ctrl+Alt+Y"
      "Ctrl+Alt+Shift+Y"
      "Ctrl+Mod5+U"
      "Ctrl+Mod5+D"
      "Ctrl+Mod5+M"
      "Ctrl+Mod5+P"
      "Ctrl+Mod5+N"
      "Ctrl+Mod5+Shift+P"
      "Ctrl+Mod5+I"
      "Ctrl+Mod5+Shift+I"
      "Ctrl+Mod5+L"
      "Ctrl+Mod5+C"
      "Ctrl+Mod5+Shift+E"
      "Ctrl+Mod5+W"
      "Ctrl+Mod5+Shift+Q"
      "Ctrl+Mod5+X"
      "Ctrl+Mod5+G"
      "Ctrl+Mod5+Y"
    ]
    ++ lib.concatMap (key: ["Ctrl+Alt+${key}" "Ctrl+Alt+Shift+${key}"]) workspaceKeys
    ++ lib.optional (builtins.elem "screenCaptureToolbar" niriHome.my.desktop.dux.plugins) "Ctrl+Mod5+Shift+S"
  );
  missing = lib.subtractLists niriKeys requiredNiriKeys;
  allowedNiriKeyParts = ["ctrl" "alt" "mod5" "shift" "tab"];
  unsupportedBindings =
    lib.filter (
      key:
        lib.any (
          part:
            !(builtins.elem part allowedNiriKeyParts || builtins.match "[a-z]" part != null)
        ) (lib.splitString "+" key)
    )
    niriKeys;
  duplicateNiriKeys = lib.filter (key: builtins.length (lib.filter (other: other == key) niriKeys) > 1) (lib.unique niriKeys);
  dmsBindings =
    [
      ''spawn "dms" "ipc" "call" "audio" "increment" "3";''
      ''spawn "dms" "ipc" "call" "audio" "decrement" "3";''
      ''spawn "dms" "ipc" "call" "audio" "mute";''
      ''spawn "dms" "ipc" "call" "mpris" "pause";''
      ''spawn "dms" "ipc" "call" "mpris" "next";''
      ''spawn "dms" "ipc" "call" "mpris" "playPause";''
      ''spawn "dms" "ipc" "call" "mpris" "decrement";''
      ''spawn "dms" "ipc" "call" "mpris" "increment";''
      ''spawn "dms" "ipc" "call" "spotlight" "toggle";''
      ''spawn "dms" "ipc" "call" "clipboard" "toggle";''
      ''spawn "dms" "ipc" "call" "processlist" "focusOrToggle";''
      ''spawn "dms" "ipc" "call" "settings" "focusOrToggle";''
      ''spawn "dms" "ipc" "call" "powermenu" "open";''
      ''spawn "dms" "ipc" "call" "lock" "lock";''
      ''spawn "dms" "ipc" "call" "keybinds" "toggle" "niri";''
    ]
    ++ lib.optional (builtins.elem "screenCaptureToolbar" niriHome.my.desktop.dux.plugins)
    ''spawn "dms" "ipc" "call" "screenCaptureToolbar" "open";'';
  missingDmsBindings = lib.filter (binding: !(lib.hasInfix binding niriConfig)) dmsBindings;
  screenCaptureBinding = ''Ctrl+Mod5+Shift+S { spawn "dms" "ipc" "call" "screenCaptureToolbar" "open"; }'';
  screenCaptureBindingPresent = lib.hasInfix screenCaptureBinding niriConfig;
  niriSessionEnvironment = "dbus-update-activation-environment --systemd WAYLAND_DISPLAY NIRI_SOCKET SSH_AUTH_SOCK XDG_CURRENT_DESKTOP=niri";

  validated = lib.mapAttrsToList (environment: _:
    pkgs.writeText "niri-${environment}.kdl" (fileText (homeOf environment) "niri/config.kdl"))
  (lib.filterAttrs (_: e: e.compositor == "niri") discover.environments);

  duxHostChecks =
    lib.mapAttrsToList (
      hostName: host: let
        metadata = hostMetadata.${hostName};
        username = metadata.primaryUser;
        hostUser = metadata.userSettings.${username};
        plugins = hostUser.desktop.dux.plugins;
        home = host.config.home-manager.users.${username};
        settings = builtins.fromJSON (builtins.readFile home.home.file.".config/dms/settings.json".source);
        pluginSettings = builtins.fromJSON (builtins.readFile home.home.file.".config/dms/plugin_settings.json".source);
        defaultBar = lib.findFirst (bar: (bar.id or "") == "default") {} settings.barConfigs;
        widgetIds = map (widget: widget.id or "") (defaultBar.rightWidgets or []);
        installedPlugins = host.config.programs.dank-material-shell.plugins or {};
        systemPackages = map lib.getName host.config.environment.systemPackages;
        sessionEnvironment = host.config.environment.extraInit or "";
        hasBitwarden = builtins.elem "bitwarden" plugins;
        hasDockerManager = builtins.elem "dockerManager" plugins;
        hasScreenCapture = builtins.elem "screenCaptureToolbar" plugins;
      in
        require (home.my.desktop.dux.plugins == plugins) "${hostName} Home Manager plugins differ from its host-user declaration"
        && require ((pluginSettings ? bitwarden) == hasBitwarden) "${hostName} Bitwarden plugin settings do not match the declared access"
        && require ((builtins.elem "bitwarden" widgetIds) == hasBitwarden) "${hostName} Bitwarden bar widget does not match the declared access"
        && require ((installedPlugins ? bitwardenDankbar) == hasBitwarden) "${hostName} Bitwarden plugin installation does not match the declared access"
        && require ((builtins.elem "bitwarden-cli" systemPackages) == hasBitwarden) "${hostName} Bitwarden CLI package does not match the declared access"
        && require ((host.config.my.desktop.sshAgentSocket != null) == hasBitwarden) "${hostName} NixOS SSH-agent socket does not match the declared access"
        && require ((home.my.desktop.sshAgentSocket != null) == hasBitwarden) "${hostName} Home Manager SSH-agent socket does not match the declared access"
        && require ((lib.hasInfix "export SSH_AUTH_SOCK=" sessionEnvironment) == hasBitwarden) "${hostName} session environment overrides SSH_AUTH_SOCK without the declared agent"
        && require ((installedPlugins ? DockerManager) == hasDockerManager) "${hostName} Docker Manager installation does not match its declaration"
        && require ((builtins.elem "dockerManager" widgetIds) == hasDockerManager) "${hostName} Docker Manager bar widget does not match its declaration"
        && require ((installedPlugins ? screenCaptureToolbar) == hasScreenCapture) "${hostName} screen-capture installation does not match its declaration"
    )
    nixosConfigurations;
in
  assert require (wronglyAccepted == []) "accepted invalid input: ${lib.concatStringsSep ", " wronglyAccepted}";
  assert require (lib.all (e:
    single e
    == {
      compositors = [discover.environments.${e}.compositor];
      inherit (discover.environments.${e}) shell;
      visualProfile = "performance";
    }) (builtins.attrNames discover.environments)) "wrong desktop selection";
  assert require (several.desktop.compositors == ["niri" "sway"]) "the default must come first";
  assert require (accepts base && (validate name base).environments == ["sway-dux"]) "no declaration must mean sway-dux";
  assert require (missing == []) "keyboard-compatible Niri shortcuts missing: ${lib.concatStringsSep ", " missing}";
  assert require (unsupportedBindings == []) "Niri bindings use keys or modifiers outside the allowed Ctrl/Alt/AltGr/Shift/Tab set: ${lib.concatStringsSep ", " unsupportedBindings}";
  assert require (duplicateNiriKeys == []) "Niri bindings conflict on: ${lib.concatStringsSep ", " duplicateNiriKeys}";
  assert require (missingDmsBindings == []) "Dux shortcuts missing on niri: ${lib.concatStringsSep ", " missingDmsBindings}";
  assert require (screenCaptureBindingPresent == builtins.elem "screenCaptureToolbar" niriHome.my.desktop.dux.plugins) "Niri screen-capture binding does not match the selected Dux plugin";
  assert require (lib.hasInfix niriSessionEnvironment niriConfig) "Niri session environment is not exported for Dux and user services";
  assert require (lib.all lib.id duxHostChecks) "Dux plugin packages and settings must match each host user's declaration";
    pkgs.runCommand "environments" {nativeBuildInputs = [pkgs.niri];} ''
      for config in ${lib.concatStringsSep " " validated}; do
        niri validate -c "$config"
      done
      touch "$out"
    ''
