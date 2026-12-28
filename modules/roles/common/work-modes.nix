# Base system = profiles.default; the other built profiles are specialisations.
{
  config,
  lib,
  hostMetadata,
  ...
}: let
  packageModules = import ./work-profile-packages.nix;

  inherit (hostMetadata.profiles) build default;

  specialisations =
    lib.filterAttrs (name: _: name != default && builtins.elem name build) packageModules;
in {
  system.nixos.label = "NixOS-${config.system.nixos.version}-${default}";

  home-manager.extraSpecialArgs.workProfile = default;

  specialisation =
    lib.mapAttrs (name: _: {
      configuration = {
        system.nixos.label =
          lib.mkForce "NixOS-${config.system.nixos.version}-${name}";

        home-manager.extraSpecialArgs = lib.mkForce (
          config.home-manager.extraSpecialArgs
          // {workProfile = name;}
        );
      };
    })
    specialisations;
}
