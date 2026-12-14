inputs: let
  system = "x86_64-linux";
  inherit (inputs.nixpkgs) lib;
  pkgs = import inputs.nixpkgs {
    inherit system;
    config.allowUnfree = true;
  };

  inherit (import ./hosts.nix {inherit inputs;}) nixosConfigurations hostMetadata;
in {
  inherit nixosConfigurations;

  formatter.${system} = import ./formatter.nix {inherit pkgs;};

  packages.${system} = import ./packages.nix {
    inherit pkgs;
  };

  checks.${system} = import ./checks.nix {
    inherit pkgs lib nixosConfigurations hostMetadata;
    homeManager = inputs.home-manager;
    sopsModule = inputs.sops-nix.homeManagerModules.sops;
  };

  devShells.${system}.default = import ./devshell.nix {
    inherit pkgs;
  };
}
