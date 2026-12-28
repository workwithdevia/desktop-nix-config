# Accounts and Home Manager profiles of one host.
#
# Home Manager layers, from general to specific:
#   role -> users/<user> -> components and features -> composition
#   -> hosts/<host>/users/<user>.nix (optional)
{
  lib,
  inputs,
  discover,
  hostname,
  metadata,
  specialArgs,
  roleModules,
  desktopModules,
  featureModules,
}: {pkgs, ...}: let
  hostDir = ../hosts + "/${hostname}";
  forEachUser = lib.genAttrs metadata.users;
in {
  users.users =
    forEachUser (name:
      import (../users + "/${name}/account.nix") {inherit pkgs;});

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "backup";
    extraSpecialArgs = specialArgs;
    sharedModules = [inputs.sops-nix.homeManagerModules.sops];

    users = forEachUser (name: let
      hostOverride = hostDir + "/users/${name}.nix";
      ownSecrets = hostDir + "/users/${name}.secrets.yaml";
    in {
      imports =
        roleModules
        ++ [(../users + "/${name}/home.nix")]
        ++ discover.desktopOptions
        ++ featureModules
        ++ desktopModules
        ++ lib.optional (builtins.pathExists hostOverride) hostOverride;

      # Encrypted Home Manager secrets: the user's own file, else the host's.
      sops.defaultSopsFile =
        if builtins.pathExists ownSecrets
        then ownSecrets
        else hostDir + "/secrets.yaml";

      home = {
        username = name;
        homeDirectory = "/home/${name}";
        inherit (metadata) stateVersion;
      };
    });
  };
}
