# Esquema de hosts/<host>/meta.nix. Devuelve los metadatos validados y completos.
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
      name = str "Nombre del conector (p. ej. eDP-1).";
      width = mkOption {type = types.ints.positive;};
      height = mkOption {type = types.ints.positive;};
      x = int0;
      y = int0;
      focus = bool "Monitor enfocado al iniciar la sesión.";
      workspaces = mkOption {
        type = types.listOf types.ints.positive;
        default = [];
      };
    };
  };

  schema.options = {
    system = mkOption {type = types.enum ["x86_64-linux" "aarch64-linux"];};
    stateVersion = str "Versión de estado de NixOS y Home Manager.";
    hostAgeRecipient = nullable types.str;
    users = mkOption {type = types.nonEmptyListOf types.nonEmptyStr;};
    primaryUser = str "Cuenta principal: greeter, AgroLab y checks.";
    role = mkOption {type = types.enum discover.roles;};
    desktop = mkOption {type = types.enum discover.compositions;};
    homeTmpfsSize = str "Tamaño del tmpfs de cada /home.";
    defaultWorkProfile = mkOption {type = types.enum discover.workProfiles;};
    features =
      lib.mapAttrs (_: feature: bool feature.description) discover.features;
    keyboard = {
      layout = str "Distribución XKB del compositor.";
      variant = strOr "";
      options = strOr "";
      numlock = bool "Activa NumLock al iniciar.";
      # null: X11/XWayland usa la misma distribución que el compositor.
      systemLayout = nullable types.nonEmptyStr;
      # null: la consola usa la misma distribución que el compositor.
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
          source = str "Monitor de origen.";
          target = str "Monitor que muestra la copia.";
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
  then fail "faltan los campos obligatorios: ${lib.concatStringsSep ", " missing}"
  else if unknownUsers != []
  then fail "usuarios sin users/<nombre>/{account,home}.nix: ${lib.concatStringsSep ", " unknownUsers}"
  else if !(builtins.elem meta.primaryUser meta.users)
  then fail "primaryUser (${meta.primaryUser}) debe estar en users"
  else if !(lib.allUnique outputNames && lib.allUnique workspaces)
  then fail "displays.outputs repite nombres o workspaces"
  else if mirror != null && !(builtins.elem mirror.source outputNames && builtins.elem mirror.target outputNames)
  then fail "displays.mirror debe referirse a monitores de displays.outputs"
  else builtins.deepSeq meta meta
