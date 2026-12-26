# Discovers machines: each hosts/ folder with its meta.nix is a host.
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
    # Role and composition share a contract: { nixos = [...]; home = [...]; }.
    role = import (../modules/roles + "/${metadata.role}");
    desktop = import (../modules/desktop/compositions + "/${metadata.desktop}");

    inherit (metadata) system;

    specialArgs = {
      inherit inputs system hostname;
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

          {
            networking.hostName = hostname;
            sops = {
              # Encrypted host file; only ciphertext enters the Nix store.
              defaultSopsFile = ../hosts + "/${hostname}/system-secrets.yaml";
              # NixOS decrypts with this machine's persistent SSH host identity.
              age.sshKeyPaths = ["/etc/ssh/ssh_host_ed25519_key"];
            };

            nixpkgs.config.allowUnfree = true;
          }
          (import ./users.nix {
            inherit lib inputs discover hostname metadata specialArgs;
            roleModules = role.home;
            desktopModules = desktop.home;
            featureModules = featureModules "home";
          })
        ];
    };
in {
  inherit hostMetadata mkHost discover;
  nixosConfigurations = lib.mapAttrs mkHost hostMetadata;
}
