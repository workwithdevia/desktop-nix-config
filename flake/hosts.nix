{
  inputs,
  system,
  username,
}: let
  hostMetadata = {
    pc-wwd = {
      role = "desktop";
      homeTmpfsSize = "8G";
      defaultWorkProfile = "Development";
      displays = {
        comment = "Display settings for multi-monitor desktop";
        commands = [
          "output HDMI-A-2 pos 0 0 res 1920x1080"
          "output DP-2 pos 1920 0 res 1920x1080"
          "focus HDMI-A-2"
          "workspace 1 output HDMI-A-2"
          "workspace 2 output DP-2"
        ];
      };
    };
    pc-portatil = {
      role = "laptop";
      homeTmpfsSize = "4G";
      defaultWorkProfile = "SecurityAudit";
      displays = {
        comment = "Display settings for laptop";
        commands = [
          "output eDP-1 pos 0 0 res 1920x1080"
          "workspace 1 output eDP-1"
        ];
      };
    };
  };

  mkHost = hostname: metadata:
    assert builtins.elem metadata.role ["desktop" "laptop"]; let
      isLaptop = metadata.role == "laptop";
    in
      inputs.nixpkgs.lib.nixosSystem {
        inherit system;

        specialArgs = {
          inherit inputs username system hostname isLaptop;
          hostMetadata = metadata;
        };

        modules =
          # Disko se habilita exclusivamente para el desktop.
          (inputs.nixpkgs.lib.optionals (hostname == "pc-wwd") [
            inputs.disko.nixosModules.disko
            ../hosts/pc-wwd/disko/nvme-root.nix
            ../hosts/pc-wwd/disko/ssd-persist.nix
          ])
          ++ [
            ../hosts/${hostname}/configuration.nix
            inputs.impermanence.nixosModules.impermanence

            {
              nixpkgs.config.allowUnfree = true;
            }

            inputs.home-manager.nixosModules.home-manager

            {
              home-manager = {
                useGlobalPkgs = true;
                useUserPackages = true;
                backupFileExtension = "backup";

                extraSpecialArgs = {
                  inherit inputs username system hostname isLaptop;
                  hostMetadata = metadata;
                };

                sharedModules = [
                  inputs.sops-nix.homeManagerModules.sops
                ];

                users.${username}.imports = [
                  ../hosts/${hostname}/home.nix
                ];
              };
            }
          ];
      };
in
  builtins.mapAttrs mkHost hostMetadata
