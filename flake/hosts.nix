# Discovers machines: each <declarations>/hosts/<name>/host.toml is a host.
{
  inputs,
  declarations,
}: let
  inherit (inputs.nixpkgs) lib;

  hostsRoot = declarations + "/hosts";
  usersRoot = declarations + "/users";

  discover = import ./discover.nix {
    inherit lib;
    extraRoot = declarations;
  };
  validate = import ./meta-schema.nix {inherit lib discover usersRoot;};
  validateUser = import ./user-schema.nix {inherit lib usersRoot;};

  readToml = path: builtins.fromTOML (builtins.readFile path);

  # A freshly initialised declarations repository has no hosts yet.
  hostNames = lib.optionals (builtins.pathExists hostsRoot) (discover.dirs hostsRoot);

  hostMetadata =
    lib.genAttrs hostNames
    (name: validate name (readToml (hostsRoot + "/${name}/host.toml")));

  featureModules = class:
    lib.concatMap (feature: feature.${class}) (builtins.attrValues discover.features);

  mkHost = hostname: metadata: let
    hostDir = hostsRoot + "/${hostname}";

    common = import ../modules/roles/common;
    roles = map (name: discover.roles.${name}) metadata.roles;
    roleModules = class: lib.unique (common.${class} ++ lib.concatMap (role: role.${class}) roles);
    desktop = import (../modules/desktop/compositions + "/${metadata.desktop}");

    diskoDir = hostDir + "/disko";
    diskoModules = lib.optionals (builtins.pathExists diskoDir) (
      [inputs.disko.nixosModules.disko]
      ++ map (file: diskoDir + "/${file}")
      (builtins.filter (lib.hasSuffix ".nix") (builtins.attrNames (builtins.readDir diskoDir)))
    );

    # Machine facts that have to stay Nix; configuration.nix is an escape hatch.
    localModules = builtins.filter builtins.pathExists [
      (hostDir + "/hardware-configuration.nix")
      (hostDir + "/configuration.nix")
    ];

    userData =
      lib.genAttrs metadata.users
      (name: validateUser name (readToml (usersRoot + "/${name}/user.toml")));
    uids = map (user: user.uid) (builtins.attrValues userData);

    inherit (metadata) system;

    specialArgs = {
      inherit inputs system hostname hostDir;
      hostMetadata = metadata;
      profileManifests = discover.profiles;
    };
  in
    assert lib.allUnique uids || throw "hosts/${hostname}/host.toml: two users share a uid";
      lib.nixosSystem {
        inherit system specialArgs;

        modules =
          desktop.nixos
          ++ roleModules "nixos"
          ++ featureModules "nixos"
          ++ localModules
          ++ diskoModules
          ++ [
            inputs.impermanence.nixosModules.impermanence
            inputs.sops-nix.nixosModules.sops
            inputs.home-manager.nixosModules.home-manager

            {
              networking.hostName = hostname;
              sops = {
                # Encrypted host file; only ciphertext enters the Nix store.
                defaultSopsFile = hostDir + "/system-secrets.yaml";
                # NixOS decrypts with this machine's persistent SSH host identity.
                age.sshKeyPaths = ["/etc/ssh/ssh_host_ed25519_key"];
              };

              nixpkgs.config.allowUnfree = true;
            }
            (import ./users.nix {
              inherit lib inputs discover metadata specialArgs hostDir usersRoot userData;
              roleModules = roleModules "home";
              desktopModules = desktop.home;
              featureModules = featureModules "home";
            })
          ];
      };
in {
  inherit hostMetadata mkHost discover validate validateUser;
  nixosConfigurations = lib.mapAttrs mkHost hostMetadata;
}
