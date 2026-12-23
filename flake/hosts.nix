# Descubre los equipos: cada carpeta de hosts/ con su meta.nix es un host.
{inputs}: let
  inherit (inputs.nixpkgs) lib;

  discover = import ./discover.nix {inherit lib;};
  validate = import ./meta-schema.nix {inherit lib discover;};

  hostMetadata =
    lib.genAttrs (discover.dirs ../hosts)
    (name: validate name (import (../hosts + "/${name}/meta.nix")));

  featureModules = class:
    lib.concatMap (feature: feature.${class}) (builtins.attrValues discover.features);

  mkHost = hostname: metadata: let
    # Rol y composición comparten contrato: { nixos = [...]; home = [...]; }.
    role = import (../modules/roles + "/${metadata.role}");
    desktop = import (../modules/desktop/compositions + "/${metadata.desktop}");

    inherit (metadata) system;

    specialArgs = {
      inherit inputs system hostname;
      isLaptop = metadata.role == "laptop";
      hostMetadata = metadata;
    };
  in
    lib.nixosSystem {
      inherit system specialArgs;

      modules =
        desktop.nixos
        ++ role.nixos
        ++ featureModules "nixos"
        ++ [
          (../hosts + "/${hostname}/configuration.nix")
          inputs.impermanence.nixosModules.impermanence
          inputs.sops-nix.nixosModules.sops
          inputs.home-manager.nixosModules.home-manager

          ({pkgs, ...}: {
            networking.hostName = hostname;
            sops = {
              # Encrypted host file; only ciphertext enters the Nix store.
              defaultSopsFile = ../hosts + "/${hostname}/system-secrets.yaml";
              # NixOS decrypts with this machine's persistent SSH host identity.
              age.sshKeyPaths = ["/etc/ssh/ssh_host_ed25519_key"];
            };

            nixpkgs.config.allowUnfree = true;

            users.users =
              lib.genAttrs metadata.users (name:
                import (../users + "/${name}/account.nix") {inherit pkgs;});

            home-manager = {
              useGlobalPkgs = true;
              useUserPackages = true;
              backupFileExtension = "backup";
              extraSpecialArgs = specialArgs;
              sharedModules = [inputs.sops-nix.homeManagerModules.sops];

              users = lib.genAttrs metadata.users (name: {
                imports =
                  role.home
                  ++ [(../users + "/${name}/home.nix")]
                  ++ discover.desktopOptions
                  ++ featureModules "home"
                  ++ desktop.home;

                home = {
                  username = name;
                  homeDirectory = "/home/${name}";
                  inherit (metadata) stateVersion;
                };
              });
            };
          })
        ];
    };
in {
  inherit hostMetadata mkHost discover;
  nixosConfigurations = lib.mapAttrs mkHost hostMetadata;
}
