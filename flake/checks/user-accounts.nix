# Every normal account gets its hash from SOPS before it is created.
{
  pkgs,
  lib,
  nixosConfigurations,
  hostMetadata,
}: let
  checkHost = hostName: host: let
    inherit (host) config;
    failed = map (a: a.message) (builtins.filter (a: !a.assertion) config.assertions);
    normal = lib.filterAttrs (_: user: user.isNormalUser) config.users.users;
    fromSops = name: user: let
      secret = config.sops.secrets."users/${name}/password-hash";
    in
      secret.neededForUsers && user.hashedPasswordFile == secret.path;
    principal = hostMetadata.${hostName}.primaryUser;
  in
    if failed != []
    then throw "${hostName}: ${lib.concatStringsSep "\n" failed}"
    else
      !config.users.mutableUsers
      && lib.all lib.id (lib.mapAttrsToList fromSops normal)
      && builtins.elem "wheel" normal.${principal}.extraGroups
      && config.security.sudo.wheelNeedsPassword;
in
  assert lib.all lib.id (lib.mapAttrsToList checkHost nixosConfigurations);
    pkgs.runCommand "user-accounts" {} ''
      touch "$out"
    ''
