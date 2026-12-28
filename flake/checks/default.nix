{
  pkgs,
  lib,
  nixosConfigurations,
  hostMetadata,
  mkHost,
  discover,
  validate,
  declarations,
  persistedPaths,
  homeManager,
  sopsModule,
}:
{
  role-boundaries = import ./role-boundaries.nix {
    inherit pkgs lib nixosConfigurations hostMetadata declarations homeManager sopsModule;
  };
  user-accounts = import ./user-accounts.nix {inherit pkgs lib nixosConfigurations hostMetadata;};
  persisted-paths = import ./persisted-paths.nix {
    inherit pkgs lib nixosConfigurations persistedPaths declarations;
  };
  schema-validation = import ./schema.nix {inherit pkgs lib validate declarations hostMetadata;};
}
// import ./compositions.nix {inherit pkgs lib hostMetadata mkHost discover;}
// import ./quality.nix {inherit pkgs;}
# Every physical workstation is build-checked without activating it.
// lib.mapAttrs' (
  hostName: host:
    lib.nameValuePair "host-${hostName}" host.config.system.build.toplevel
)
nixosConfigurations
