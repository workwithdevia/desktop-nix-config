# Builds every flake output from a declaration root (hosts/, users/, identities/).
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

  hostsFor = root:
    import ./hosts.nix {
      inherit inputs;
      declarations = root;
    };

  inherit
    (hostsFor declarations)
    nixosConfigurations
    hostMetadata
    mkHost
    discover
    validate
    validateUser
    validateHostUser
    ;

  persistedPaths = import ./persisted-paths.nix {inherit lib;};
in {
  inherit nixosConfigurations;

  lib = {
    inherit (discover) catalogue;

    persistedPaths =
      lib.mapAttrs (_: host: persistedPaths host.config) nixosConfigurations;

    inventory =
      lib.mapAttrs (_: meta: {
        inherit (meta) system users roles features isLaptop desktop;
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

  templates.declarations = {
    path = ../templates/declarations;
    description = "Host and user declarations in their own repository.";
  };

  formatter.${system} = import ./formatter.nix {inherit pkgs;};

  packages.${system} = import ./packages.nix {inherit pkgs declarations;};

  checks.${system} = import ./checks {
    inherit pkgs lib nixosConfigurations hostMetadata mkHost discover validate validateUser validateHostUser declarations persistedPaths hostsFor;
    homeManager = inputs.home-manager;
    sopsModule = inputs.sops-nix.homeManagerModules.sops;
  };

  devShells.${system}.default = import ./devshell.nix {
    inherit pkgs;
  };
}
