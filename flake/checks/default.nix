{
  pkgs,
  lib,
  nixosConfigurations,
  hostMetadata,
  mkHost,
  discover,
  validate,
  validateUser,
  validateHostUser,
  declarations,
  persistedPaths,
  hostsFor,
  homeManager,
  sopsModule,
}:
{
  user-accounts = import ./user-accounts.nix {inherit pkgs lib nixosConfigurations hostMetadata;};
  persisted-paths = import ./persisted-paths.nix {
    inherit pkgs lib nixosConfigurations persistedPaths declarations;
  };
  declaration-hygiene = import ./declaration-hygiene.nix {inherit pkgs lib declarations;};
  declaration-module-boundary = import ./declaration-boundary.nix {inherit pkgs lib declarations;};
}
# Checks that need a real host as their base declaration.
// lib.optionalAttrs (hostMetadata != {}) {
  role-boundaries = import ./role-boundaries.nix {
    inherit pkgs lib nixosConfigurations hostMetadata declarations discover homeManager sopsModule;
  };
  schema-validation = import ./schema.nix {
    inherit pkgs lib validate validateUser validateHostUser declarations hostMetadata;
  };
  external-declarations = import ./external-declarations.nix {
    inherit pkgs lib declarations hostMetadata hostsFor;
  };
  feature-contract = import ./features.nix {
    inherit pkgs lib validate declarations hostMetadata discover;
  };
  persist-audit = import ./persist-audit.nix {inherit pkgs lib hostMetadata mkHost;};
  environments = import ./environments.nix {
    inherit pkgs lib nixosConfigurations validate declarations hostMetadata mkHost discover;
  };
}
// import ./compositions.nix {inherit pkgs lib hostMetadata mkHost discover;}
// import ./quality.nix {inherit pkgs;}
# Every physical workstation is build-checked without activating it.
// lib.mapAttrs' (
  hostName: host:
    lib.nameValuePair "host-${hostName}" host.config.system.build.toplevel
)
nixosConfigurations
