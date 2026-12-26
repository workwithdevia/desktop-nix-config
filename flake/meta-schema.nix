# Schema of hosts/<host>/meta.nix. Returns the validated, complete metadata.
{
  lib,
  discover,
}: hostname: raw: let
  inherit (lib) mkOption types;
  file = "hosts/${hostname}/meta.nix";
  fail = message: throw "${file}: ${message}";

  required = [
    "system"
    "stateVersion"
    "users"
    "primaryUser"
    "role"
    "desktop"
    "homeTmpfsSize"
    "defaultWorkProfile"
    "displays"
    "keyboard"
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
  bool = description:
    mkOption {
      type = types.bool;
      default = false;
      inherit description;
    };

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
    primaryUser = str "Cuenta principal: greeter, AgroLab y checks.";
    role = mkOption {type = types.enum discover.roles;};
    desktop = mkOption {type = types.enum discover.compositions;};
    homeTmpfsSize = str "Size of the tmpfs for each /home.";
    defaultWorkProfile = mkOption {type = types.enum discover.workProfiles;};
    features =
      lib.mapAttrs (_: feature: bool feature.description) discover.features;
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
      # null: X11/XWayland uses the same layout as the compositor.
      systemLayout = nullable types.nonEmptyStr;
      # null: the console uses the same layout as the compositor.
      consoleKeyMap = nullable types.nonEmptyStr;
    };
    displays = {
      comment = strOr "Monitores";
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

  meta =
    (lib.evalModules {
      modules = [
        schema
        {
          _file = file;
          config = raw;
        }
      ];
    }).config;

  outputNames = map (o: o.name) meta.displays.outputs;
  workspaces = lib.concatMap (o: o.workspaces) meta.displays.outputs;
  inherit (meta.displays) mirror;
  unknownUsers =
    builtins.filter (
      user:
        !(builtins.pathExists (../users + "/${user}/account.nix")
          && builtins.pathExists (../users + "/${user}/home.nix"))
    )
    meta.users;
in
  if missing != []
  then fail "missing required fields: ${lib.concatStringsSep ", " missing}"
  else if unknownUsers != []
  then fail "users without users/<name>/{account,home}.nix: ${lib.concatStringsSep ", " unknownUsers}"
  else if !(builtins.elem meta.primaryUser meta.users)
  then fail "primaryUser (${meta.primaryUser}) must be listed in users"
  else if !(lib.allUnique outputNames && lib.allUnique workspaces)
  then fail "displays.outputs has duplicate names or workspaces"
  else if meta.features.droidcam && meta.network.droidcamAddress == null
  then fail "features.droidcam needs network.droidcamAddress"
  else if mirror != null && !(builtins.elem mirror.source outputNames && builtins.elem mirror.target outputNames)
  then fail "displays.mirror must refer to monitors in displays.outputs"
  else builtins.deepSeq meta meta
