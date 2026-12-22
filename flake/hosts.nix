# Descubre los equipos: cada carpeta de hosts/ con su meta.nix es un host.
{inputs}: let
  inherit (inputs.nixpkgs) lib;

  hostNames =
    builtins.attrNames
    (lib.filterAttrs (_: type: type == "directory") (builtins.readDir ../hosts));

  hostMetadata = lib.genAttrs hostNames (name: import (../hosts + "/${name}/meta.nix"));

  mkHost = hostname: metadata:
    assert builtins.elem metadata.role ["desktop" "laptop"];
    assert metadata.users != [];
    assert lib.assertMsg (builtins.pathExists (../modules/desktop/compositions + "/${metadata.desktop}/default.nix"))
    "${hostname}: composición de escritorio desconocida: ${metadata.desktop}";
    let
      desktop = import (../modules/desktop/compositions + "/${metadata.desktop}");

      inherit (metadata) system;

      specialArgs = {
        inherit inputs system hostname;
        isLaptop = metadata.role == "laptop";
        hostMetadata = metadata;
      };

      roleDir = ../modules/roles + "/${metadata.role}";
    in
      lib.nixosSystem {
        inherit system specialArgs;

        modules =
          desktop.nixos
          ++ [
            (roleDir + "/nixos.nix")
            (../hosts + "/${hostname}/configuration.nix")
            inputs.impermanence.nixosModules.impermanence
            inputs.sops-nix.nixosModules.sops
            ../modules/nixos/services/gitlab-runner.nix
            inputs.home-manager.nixosModules.home-manager

            ({pkgs, ...}: {
              networking.hostName = hostname;
              sops = {
                # Encrypted host file; only ciphertext enters the Nix store.
                defaultSopsFile = ../hosts + "/${hostname}/system-secrets.yaml";
                # NixOS decrypts with this machine's persistent SSH host identity.
                age.sshKeyPaths = ["/etc/ssh/ssh_host_ed25519_key"];
              };

              # Runner remains opt-in until this host's SOPS recipient and unique
              # GitLab runner authentication token have been provisioned.
              my.services.gitlabRunner.enable = metadata.features.gitlabRunner or false;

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
                    [
                      (roleDir + "/home.nix")
                      (../users + "/${name}/home.nix")
                    ]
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
  inherit hostMetadata;
  nixosConfigurations = lib.mapAttrs mkHost hostMetadata;
}
