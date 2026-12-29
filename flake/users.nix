# Accounts and Home Manager profiles of one host.
#
# Home Manager layers, from general to specific:
#   roles -> user.toml -> users/<user>/home.nix (optional) -> components,
#   features and composition -> hosts/<host>/users/<user>.nix (optional)
{
  lib,
  inputs,
  discover,
  metadata,
  specialArgs,
  hostDir,
  usersRoot,
  userData,
  roleModules,
  desktopModules,
  featureModules,
}: {pkgs, ...}: let
  forEachUser = lib.genAttrs metadata.users;
  shells = {
    inherit (pkgs) zsh;
    bash = pkgs.bashInteractive;
  };
in {
  users.users = forEachUser (name: let
    user = userData.${name};
  in {
    isNormalUser = true;
    extraGroups = user.groups;
    shell = shells.${user.shell};
    openssh.authorizedKeys.keys = user.authorizedKeys;
    inherit (user) uid description;
  });

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "backup";
    extraSpecialArgs = specialArgs;
    sharedModules = [inputs.sops-nix.homeManagerModules.sops];

    users = forEachUser (name: let
      userHome = usersRoot + "/${name}/home.nix";
      hostOverride = hostDir + "/users/${name}.nix";
      ownSecrets = hostDir + "/users/${name}.secrets.yaml";
    in {
      imports =
        roleModules
        ++ [
          (import ../modules/users/from-data.nix {
            inherit usersRoot;
            user = userData.${name};
            inherit (metadata) features;
          })
        ]
        ++ lib.optional (builtins.pathExists userHome) userHome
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
