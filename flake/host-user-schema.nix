# Schema for host-specific settings of one declared user.
{
  lib,
  identitiesRoot,
}: hostname: username: raw: let
  inherit (lib) mkOption types;
  file = "hosts/${hostname}/host.toml[userSettings.${username}]";
  fail = message: throw "${file}: ${message}";
  nullable = type:
    mkOption {
      type = types.nullOr type;
      default = null;
    };
  isPrivateMaterial = import ./private-material.nix {inherit lib;};

  schema.options = {
    sops = {
      mode = mkOption {
        type = types.enum ["bitwarden" "physical"];
        description = "SOPS identity provider for this user on this host.";
      };
      identityDescriptor = nullable types.nonEmptyStr;
      sshPrivateKey = nullable (types.strMatching "/[A-Za-z0-9._@+/-]+");
      fingerprint = mkOption {type = types.strMatching "SHA256:.+";};
      enableBitwardenAgent = mkOption {
        type = types.bool;
        default = false;
      };
    };

    desktop.dux.plugins = mkOption {
      type = types.listOf (types.enum ["bitwarden" "dockerManager" "screenCaptureToolbar"]);
      default = [];
      description = "Dux plugins enabled for this user on this host.";
    };
  };

  hostUser =
    (lib.evalModules {
      modules = [
        schema
        {
          _file = file;
          config = raw;
        }
      ];
    }).config;

  missing = builtins.filter (field: !(raw ? ${field})) ["sops"];
  inherit (hostUser.sops) mode identityDescriptor sshPrivateKey enableBitwardenAgent;
  plugins = hostUser.desktop.dux.plugins;
  descriptor =
    if identityDescriptor == null
    then null
    else identitiesRoot + "/${identityDescriptor}";
  descriptorInvalid =
    identityDescriptor
    != null
    && (
      lib.hasPrefix "/" identityDescriptor
      || builtins.elem ".." (lib.splitString "/" identityDescriptor)
      || !(builtins.pathExists descriptor)
      || isPrivateMaterial (builtins.readFile descriptor)
    );
in
  if builtins.match "[a-zA-Z][a-zA-Z0-9-]*" hostname == null
  then fail "invalid host name"
  else if builtins.match "[a-z_][a-z0-9_-]*" username == null
  then fail "invalid user name"
  else if raw ? _module
  then fail "unknown key: _module"
  else if missing != []
  then fail "missing required fields: ${lib.concatStringsSep ", " missing}"
  else if !(lib.allUnique plugins)
  then fail "desktop.dux.plugins has duplicates"
  else if (mode == "physical") != (sshPrivateKey != null)
  then fail "physical mode requires sops.sshPrivateKey and other modes must not set it"
  else if (mode == "bitwarden") != (identityDescriptor != null)
  then fail "Bitwarden mode requires sops.identityDescriptor and other modes must not set it"
  else if enableBitwardenAgent != builtins.elem "bitwarden" plugins
  then fail "sops.enableBitwardenAgent must match the Dux Bitwarden plugin selection"
  else if mode == "bitwarden" && !enableBitwardenAgent
  then fail "Bitwarden SOPS mode requires sops.enableBitwardenAgent=true"
  else if
    sshPrivateKey
    != null
    && (
      sshPrivateKey
      != "/home/${username}/.ssh/sops_ed25519"
      || lib.hasPrefix "${builtins.storeDir}/" sshPrivateKey
    )
  then fail "sops.sshPrivateKey must be /home/${username}/.ssh/sops_ed25519 and must not point into the Nix store"
  else if identityDescriptor != null && descriptorInvalid
  then fail "sops.identityDescriptor must be a public descriptor inside identities/ and must not contain private key material"
  else if builtins.elem "bitwarden" plugins && !enableBitwardenAgent
  then fail "the Dux Bitwarden plugin requires sops.enableBitwardenAgent=true"
  else
    builtins.deepSeq hostUser (
      hostUser
      // {
        sops = hostUser.sops // {descriptorPath = descriptor;};
      }
    )
