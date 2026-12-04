{
  config,
  lib,
  ...
}: let
  packageModules = import ./work-profile-packages.nix;
  specialisations = builtins.removeAttrs packageModules ["Development"];
in {
  system.nixos.label = "NixOS-${config.system.nixos.version}-Development";
  home-manager.extraSpecialArgs.workProfile = "Development";

  specialisation =
    lib.mapAttrs (name: _: {
      configuration = {
        system.nixos.label = lib.mkForce "NixOS-${config.system.nixos.version}-${name}";
        home-manager.extraSpecialArgs =
          lib.mkForce (config.home-manager.extraSpecialArgs // {workProfile = name;});
      };
    })
    specialisations;
}
