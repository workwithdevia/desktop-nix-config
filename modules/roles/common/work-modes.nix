# Base system = profiles.default; the other built profiles are specialisations.
{
  config,
  lib,
  hostMetadata,
  ...
}: let
  inherit (hostMetadata.profiles) build default;
in {
  system.nixos.label = "NixOS-${config.system.nixos.version}-${default}";

  home-manager.extraSpecialArgs.workProfile = default;

  specialisation = lib.genAttrs (lib.remove default build) (name: {
    configuration = {
      system.nixos.label =
        lib.mkForce "NixOS-${config.system.nixos.version}-${name}";

      home-manager.extraSpecialArgs = lib.mkForce (
        config.home-manager.extraSpecialArgs
        // {workProfile = name;}
      );
    };
  });
}
