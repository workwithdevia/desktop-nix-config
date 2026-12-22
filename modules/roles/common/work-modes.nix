{
  config,
  lib,
  hostMetadata ? {},
  ...
}: let
  packageModules = import ./work-profile-packages.nix;

  defaultProfile = hostMetadata.defaultWorkProfile or "Development";

  specialisations =
    builtins.removeAttrs packageModules [defaultProfile];
in {
  assertions = [
    {
      assertion = builtins.hasAttr defaultProfile packageModules;
      message = "Invalid defaultWorkProfile: ${defaultProfile}";
    }
  ];

  system.nixos.label = "NixOS-${config.system.nixos.version}-${defaultProfile}";

  home-manager.extraSpecialArgs.workProfile = defaultProfile;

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
