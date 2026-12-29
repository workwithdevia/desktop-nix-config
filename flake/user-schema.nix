# Schema of users/<name>/user.toml.
{
  lib,
  usersRoot,
}: name: raw: let
  inherit (lib) mkOption types;
  file = "users/${name}/user.toml";
  fail = message: throw "${file}: ${message}";

  text = mkOption {type = types.nonEmptyStr;};
  listOfType = type:
    mkOption {
      type = types.listOf type;
      default = [];
    };

  schema.options = {
    description = text;
    uid = mkOption {type = types.ints.between 1000 59999;};
    shell = mkOption {
      type = types.enum ["zsh" "bash"];
      default = "zsh";
    };
    groups = listOfType types.nonEmptyStr;
    authorizedKeys = listOfType (types.strMatching "(ssh|ecdsa|sk)-.+ .+");
    secrets = listOfType types.nonEmptyStr;
    # Secrets this user receives only on hosts that enable the feature.
    featureSecrets.gpuRemote = listOfType (types.enum ["runpod-api-key" "salad-api-key"]);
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
  else if raw ? _module
  then fail "unknown key: _module"
  else if missing != []
  then fail "missing required fields: ${lib.concatStringsSep ", " missing}"
  else if !(lib.allUnique user.secrets && lib.allUnique user.groups)
  then fail "secrets or groups has duplicates"
  else if !(builtins.pathExists (usersRoot + "/${user.sops.identity}"))
  then fail "sops.identity does not exist under users/: ${user.sops.identity}"
  else builtins.deepSeq user user
