# Discovers machines: each <declarations>/hosts/<name>/host.toml is a host.
{
  inputs,
  declarations,
}: let
  inherit (inputs.nixpkgs) lib;

  hostsRoot = declarations + "/hosts";
  usersRoot = declarations + "/users";
  identitiesRoot = declarations + "/identities";
  hostModulesRoot = ../modules/hosts;
  userModulesRoot = ../modules/users;

  discover = import ./discover.nix {inherit lib;};
  validateHostUser = import ./host-user-schema.nix {inherit lib identitiesRoot;};
  validate = import ./meta-schema.nix {inherit lib discover usersRoot validateHostUser;};
  validateUser = import ./user-schema.nix {inherit lib;};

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
    hostModuleDir = hostModulesRoot + "/${hostname}";

    common = import ../modules/roles/common;
    roles = map (name: discover.roles.${name}) metadata.roles;
    roleModules = class: lib.unique (common.${class} ++ lib.concatMap (role: role.${class}) roles);
    desktop = let
      compositorNixos =
        lib.concatMap (
          name:
            [(../modules/desktop + "/${name}/nixos.nix")]
            ++ lib.optional (name == "sway") ../modules/desktop/sway/portal.nix
        )
        metadata.desktop.compositors;
      compositorHome = map (name: ../modules/desktop + "/${name}/home.nix") metadata.desktop.compositors;
      shellCompositionHome =
        map (
          name:
            ../modules/desktop/compositions + "/${name}-${metadata.desktop.shell}/home.nix"
        )
        metadata.desktop.compositors;
    in {
      # Dux remains available in GPUI mode for explicitly declared integrations.
      nixos = lib.unique (
        compositorNixos
        ++ lib.optional (metadata.desktop.shell == "gpui") ../modules/desktop/gpui/nixos.nix
        ++ lib.optional (!(builtins.elem "sway" metadata.desktop.compositors)) ../modules/desktop/common/portal.nix
        ++ [
          ../modules/desktop/common/keyring.nix
          ../modules/desktop/dux/nixos.nix
          ../modules/desktop/dux/greeter.nix
          ../modules/desktop/dux/apps.nix
        ]
      );
      home = lib.unique (
        compositorHome
        ++ [
          ../modules/desktop/dux/home.nix
          ../modules/desktop/dux/dcal.nix
          ../modules/desktop/common/autostart.nix
          ../modules/desktop/common/wayland-utils.nix
        ]
        ++ shellCompositionHome
        ++ lib.optional (metadata.desktop.shell == "gpui") ../modules/desktop/gpui/home.nix
      );
    };

    diskoDir = hostModuleDir + "/disko";
    diskoModules = lib.optionals (builtins.pathExists diskoDir) (
      [inputs.disko.nixosModules.disko]
      ++ map (file: diskoDir + "/${file}")
      (builtins.filter (lib.hasSuffix ".nix") (builtins.attrNames (builtins.readDir diskoDir)))
    );

    # Machine facts that have to stay Nix; configuration.nix is an escape hatch.
    localModules = builtins.filter builtins.pathExists [
      (hostModuleDir + "/hardware-configuration.nix")
      (hostModuleDir + "/configuration.nix")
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
              inherit lib inputs discover metadata specialArgs hostDir hostModuleDir userModulesRoot userData;
              roleModules = roleModules "home";
              desktopModules = desktop.home;
              featureModules = featureModules "home";
            })
          ];
      };
in {
  inherit hostMetadata mkHost discover validate validateUser validateHostUser;
  nixosConfigurations = lib.mapAttrs mkHost hostMetadata;
}
