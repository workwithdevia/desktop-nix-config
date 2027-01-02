# Schema of hosts/<host>/host.toml. Returns the validated, complete metadata.
{
  lib,
  discover,
  usersRoot,
  validateHostUser,
}: hostname: raw: let
  inherit (lib) mkOption types;
  file = "hosts/${hostname}/host.toml";
  fail = message: throw "${file}: ${message}";

  required = [
    "system"
    "stateVersion"
    "users"
    "userSettings"
    "primaryUser"
    "roles"
    "homeTmpfsSize"
    "profiles"
    "keyboard"
    "displays"
  ];
  missing = builtins.filter (field: !(raw ? ${field})) required;

  str = description:
    mkOption {
      type = types.nonEmptyStr;
      inherit description;
    };
  strOr = default:
    mkOption {
      type = types.str;
      inherit default;
    };
  nullable = type:
    mkOption {
      type = types.nullOr type;
      default = null;
    };
  int0 = mkOption {
    type = types.int;
    default = 0;
  };
  flag = default: description:
    mkOption {
      type = types.bool;
      inherit default description;
    };
  bool = flag false;

  output = types.submodule {
    options = {
      name = str "Connector name (e.g. eDP-1).";
      width = mkOption {type = types.ints.positive;};
      height = mkOption {type = types.ints.positive;};
      x = int0;
      y = int0;
      focus = bool "Monitor focused when the session starts.";
      workspaces = mkOption {
        type = types.listOf types.ints.positive;
        default = [];
      };
    };
  };

  schema.options = {
    system = mkOption {type = types.enum ["x86_64-linux" "aarch64-linux"];};
    stateVersion = str "NixOS and Home Manager state version.";
    hostAgeRecipient = nullable types.str;
    users = mkOption {type = types.nonEmptyListOf types.nonEmptyStr;};
    userSettings = mkOption {
      type = types.attrsOf types.attrs;
      default = {};
      description = "Host-specific identity and desktop settings for each user.";
    };
    primaryUser = str "Main account: greeter, AgroLab and checks.";
    roles = mkOption {type = types.nonEmptyListOf (types.enum (builtins.attrNames discover.roles));};
    # Login sessions, as "<compositor>-<shell>". Replaces the [desktop] table.
    environments = mkOption {type = types.listOf types.str;};
    defaultEnvironment = mkOption {type = types.str;};
    desktop = {
      compositors = mkOption {
        type = types.nonEmptyListOf (types.enum discover.desktopCompositors);
        description = "Wayland compositors available on this host; select one or both.";
      };
      shell = mkOption {
        type = types.enum discover.desktopShells;
        default = "dux";
        description = "Desktop shell, independent from the selected compositor(s).";
      };
      visualProfile = mkOption {
        type = types.enum ["performance" "effects"];
        default = "performance";
        description = "Desktop visual effects profile.";
      };
    };
    homeTmpfsSize = str "Size of the tmpfs for each /home.";
    timeZone = mkOption {
      type = types.nonEmptyStr;
      default = "America/Bogota";
    };
    profiles = {
      build = mkOption {type = types.nonEmptyListOf (types.enum discover.workProfiles);};
      default = mkOption {type = types.enum discover.workProfiles;};
    };
    boot = {
      systemdBoot = flag true "Use systemd-boot with EFI variables.";
      timeout = nullable types.ints.unsigned;
    };
    tuning.swappiness = nullable (types.ints.between 0 200);
    features =
      lib.mapAttrs (_: feature: bool feature.description) discover.features;
    settings =
      lib.mapAttrs (_: feature: feature.options)
      (lib.filterAttrs (_: feature: feature.options != {}) discover.features);
    network = {
      trustedSubnets = mkOption {
        type = types.listOf types.nonEmptyStr;
        default = [];
        description = "Subnets fail2ban never bans.";
      };
      droidcamAddress = nullable types.nonEmptyStr;
    };
    keyboard = {
      layout = str "XKB layout of the compositor.";
      variant = strOr "";
      options = strOr "";
      numlock = bool "Enables NumLock at startup.";
      # Unset: X11/XWayland uses the same layout as the compositor.
      systemLayout = nullable types.nonEmptyStr;
      # Unset: the console uses the same layout as the compositor.
      consoleKeyMap = nullable types.nonEmptyStr;
      # keyd device IDs (vendor:product:hash) that receive each remap.
      remap = {
        navigationKeyboards = mkOption {
          type = types.listOf types.nonEmptyStr;
          default = [];
          description = "Keyboards with Caps Lock and Alt-based navigation remaps.";
        };
        superShortcutKeyboards = mkOption {
          type = types.listOf types.nonEmptyStr;
          default = [];
          description = "Keyboards where tapping Super sends Ctrl+D.";
        };
      };
    };
    displays = {
      comment = strOr "Monitors";
      outputs = mkOption {
        type = types.listOf output;
        default = [];
      };
      mirror = nullable (types.submodule {
        options = {
          source = str "Source monitor.";
          target = str "Monitor that shows the copy.";
        };
      });
    };
  };

  # environments/defaultEnvironment and the older [desktop] table describe the
  # same selection. Exactly one form may be used; neither means sway-dux.
  declaresEnvironments = raw ? environments || raw ? defaultEnvironment;
  requested = raw.environments or ["sway-dux"];
  requestedDefault =
    raw.defaultEnvironment or (
      if builtins.isList requested && builtins.length requested == 1
      then builtins.head requested
      else null
    );
  known = builtins.attrNames discover.environments;
  invalid = builtins.filter (name: !(builtins.elem name known)) requested;
  shellsOf = names: lib.unique (map (name: discover.environments.${name}.shell) names);
  selection =
    if raw ? desktop && declaresEnvironments
    then fail "use either environments/defaultEnvironment or [desktop], not both"
    else if raw ? desktop
    then {}
    else if !(builtins.isList requested) || requested == []
    then fail "environments must be a non-empty list"
    else if invalid != []
    then fail "unknown environments: ${lib.concatMapStringsSep ", " toString invalid} (valid: ${lib.concatStringsSep ", " known})"
    else if !(lib.allUnique requested)
    then fail "environments has duplicates"
    else if requestedDefault == null
    then fail "defaultEnvironment is required when several environments are listed"
    else if !(builtins.elem requestedDefault requested)
    then fail "defaultEnvironment (${requestedDefault}) must be listed in environments"
    else if builtins.length (shellsOf requested) > 1
    then fail "environments cannot mix the dux and gpui shells on one host: gpui sessions still need Dux in the background (SSH agent used by SOPS and Git)"
    else {
      desktop = {
        # The default comes first.
        compositors = lib.unique (map (name: discover.environments.${name}.compositor) ([requestedDefault] ++ requested));
        shell = builtins.head (shellsOf requested);
      };
    };

  # Features contributed by the declared roles; host.toml may override them.
  declared = raw.roles or [];
  knownRoles =
    builtins.filter (role: builtins.isString role && discover.roles ? ${role})
    (
      if builtins.isList declared
      then declared
      else []
    );
  roleFeatures = lib.unique (lib.concatMap (role: discover.roles.${role}.features) knownRoles);

  meta =
    (lib.evalModules {
      modules = [
        schema
        {config.features = lib.genAttrs roleFeatures (_: lib.mkDefault true);}
        # Fill the form the host did not use, so both are always available.
        {
          config =
            selection
            // lib.optionalAttrs (raw ? desktop && !declaresEnvironments) (let
              names =
                lib.concatMap (compositor: ["${compositor}-${meta.desktop.shell}"])
                meta.desktop.compositors;
            in {
              environments = lib.mkDefault names;
              defaultEnvironment = lib.mkDefault (builtins.head names);
            })
            // lib.optionalAttrs (!(raw ? desktop)) {
              environments = lib.mkDefault requested;
              defaultEnvironment = lib.mkDefault requestedDefault;
            };
        }
        {
          _file = file;
          config = raw;
        }
      ];
    }).config;

  formFactors = builtins.filter (role: discover.roles.${role}.kind == "formFactor") meta.roles;
  outputNames = map (o: o.name) meta.displays.outputs;
  workspaces = lib.concatMap (o: o.workspaces) meta.displays.outputs;
  inherit (meta.displays) mirror;
  disabledSettings =
    builtins.filter (name: !(meta.features.${name} or false))
    (builtins.attrNames (raw.settings or {}));
  featureErrors = lib.concatLists (lib.mapAttrsToList (name: feature:
    lib.optionals meta.features.${name} (map (message: "features.${name} ${message}")
      (feature.check (meta.settings.${name} or {}) meta)))
  discover.features);
  unknownUsers =
    builtins.filter (user: !(builtins.pathExists (usersRoot + "/${user}/user.toml")))
    meta.users;
  userSettingNames = builtins.attrNames meta.userSettings;
  usersWithoutSettings =
    builtins.filter (user: !(meta.userSettings ? ${user})) meta.users;
  settingsForUnknownUsers =
    builtins.filter (user: !(builtins.elem user meta.users)) userSettingNames;
  validatedUserSettings =
    lib.genAttrs meta.users
    (user: validateHostUser hostname user (meta.userSettings.${user} or {}));
in
  if builtins.match "[a-zA-Z][a-zA-Z0-9-]*" hostname == null
  then fail "invalid host name"
  else if raw ? _module
  then fail "unknown key: _module"
  else if missing != []
  then fail "missing required fields: ${lib.concatStringsSep ", " missing}"
  else if unknownUsers != []
  then fail "users without users/<name>/user.toml: ${lib.concatStringsSep ", " unknownUsers}"
  else if usersWithoutSettings != []
  then fail "missing userSettings for: ${lib.concatStringsSep ", " usersWithoutSettings}"
  else if settingsForUnknownUsers != []
  then fail "userSettings declared for users not listed in users: ${lib.concatStringsSep ", " settingsForUnknownUsers}"
  else if !(lib.allUnique meta.users)
  then fail "users has duplicates"
  else if !(builtins.elem meta.primaryUser meta.users)
  then fail "primaryUser (${meta.primaryUser}) must be listed in users"
  else if !(lib.allUnique meta.roles)
  then fail "roles has duplicates"
  else if !(lib.allUnique meta.desktop.compositors)
  then fail "desktop.compositors has duplicates"
  else if builtins.length formFactors > 1
  then fail "only one form-factor role is allowed, got: ${lib.concatStringsSep ", " formFactors}"
  else if disabledSettings != []
  then fail "settings given for disabled features: ${lib.concatStringsSep ", " disabledSettings} (enable them in [features] or remove the table)"
  else if !(lib.allUnique meta.profiles.build)
  then fail "profiles.build has duplicates"
  else if !(builtins.elem meta.profiles.default meta.profiles.build)
  then fail "profiles.default (${meta.profiles.default}) must be listed in profiles.build"
  else if !(lib.allUnique outputNames && lib.allUnique workspaces)
  then fail "displays.outputs has duplicate names or workspaces"
  else if featureErrors != []
  then fail (lib.concatStringsSep "; " featureErrors)
  else if mirror != null && !(builtins.elem mirror.source outputNames && builtins.elem mirror.target outputNames)
  then fail "displays.mirror must refer to monitors in displays.outputs"
  else
    builtins.deepSeq (meta // {userSettings = validatedUserSettings;}) (
      meta
      // {
        userSettings = validatedUserSettings;
        isLaptop = builtins.elem "laptop" meta.roles;
      }
    )
