# Builds every flake output from a declaration root (hosts/ and users/).
{
  inputs,
  declarations,
}: let
  system = "x86_64-linux";
  inherit (inputs.nixpkgs) lib;
  pkgs = import inputs.nixpkgs {
    inherit system;
    config.allowUnfree = true;
  };

  inherit
    (import ./hosts.nix {inherit inputs declarations;})
    nixosConfigurations
    hostMetadata
    mkHost
    discover
    validate
    ;

  persistedPaths = import ./persisted-paths.nix {inherit lib;};
in {
  inherit nixosConfigurations;

  lib = {
    persistedPaths =
      lib.mapAttrs (_: host: persistedPaths host.config) nixosConfigurations;

    inventory =
      lib.mapAttrs (_: meta: {
        inherit (meta) system users roles features isLaptop;
        profiles = meta.profiles.build;
        defaultWorkProfile = meta.profiles.default;
      })
      hostMetadata;

    # For a separate declaration repository:
    #   outputs = {core, ...}: core.lib.mkOutputs ./.;
    mkOutputs = other:
      import ./outputs.nix {
        inherit inputs;
        declarations = other;
      };
  };

  formatter.${system} = import ./formatter.nix {inherit pkgs;};

  packages.${system} = import ./packages.nix {
    inherit pkgs;
  };

  checks.${system} = import ./checks {
    inherit pkgs lib nixosConfigurations hostMetadata mkHost discover validate declarations persistedPaths;
    homeManager = inputs.home-manager;
    sopsModule = inputs.sops-nix.homeManagerModules.sops;
  };

  devShells.${system}.default = import ./devshell.nix {
    inherit pkgs;
  };
}
