{
  pkgs,
  lib,
  nixosConfigurations,
  hostMetadata,
  mkHost,
  discover,
  validate,
  validateUser,
  declarations,
  persistedPaths,
  hostsFor,
  homeManager,
  sopsModule,
}:
{
  role-boundaries = import ./role-boundaries.nix {
    inherit pkgs lib nixosConfigurations hostMetadata declarations discover homeManager sopsModule;
  };
  user-accounts = import ./user-accounts.nix {inherit pkgs lib nixosConfigurations hostMetadata;};
  persisted-paths = import ./persisted-paths.nix {
    inherit pkgs lib nixosConfigurations persistedPaths declarations;
  };
  schema-validation = import ./schema.nix {
    inherit pkgs lib validate validateUser declarations hostMetadata;
  };
  external-declarations = import ./external-declarations.nix {
    inherit pkgs lib declarations hostMetadata hostsFor;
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
