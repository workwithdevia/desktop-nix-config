# Schema of users/<name>/user.toml.
{lib}: name: raw: let
  inherit (lib) mkOption types;
  file = "users/${name}/user.toml";
  fail = message: throw "${file}: ${message}";

  text = mkOption {type = types.nonEmptyStr;};
  textList = mkOption {
    type = types.listOf types.nonEmptyStr;
    default = [];
  };

  schema.options = {
    description = text;
    uid = mkOption {type = types.ints.between 1000 59999;};
    shell = mkOption {
      type = types.enum ["zsh" "bash"];
      default = "zsh";
    };
    groups = textList;
    authorizedKeys = textList;
    secrets = textList;
    git = mkOption {
      type = types.nullOr (types.submodule {
        options = {
          name = text;
          email = text;
        };
      });
      default = null;
    };
    sops = {
      identity = text;
      fingerprint = mkOption {type = types.strMatching "SHA256:.+";};
    };
    desktop.dux = {
      theme = mkOption {
        type = types.nullOr types.nonEmptyStr;
        default = null;
      };
      lightMode = mkOption {
        type = types.bool;
        default = false;
      };
    };
  };

  user =
    (lib.evalModules {
      modules = [
        schema
        {
          _file = file;
          config = raw;
        }
      ];
    }).config;

  missing = builtins.filter (field: !(raw ? ${field})) ["description" "uid" "sops"];
in
  if builtins.match "[a-z_][a-z0-9_-]*" name == null
  then fail "invalid user name"
  else if missing != []
  then fail "missing required fields: ${lib.concatStringsSep ", " missing}"
  else builtins.deepSeq user user
