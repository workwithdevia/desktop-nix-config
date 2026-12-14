{
  lib,
  hostMetadata,
  ...
}: let
  hostUsers = hostMetadata.users or [];
in {
  assertions = [
    {
      assertion =
        builtins.isList hostUsers
        && builtins.all (user: builtins.isString user && user != "") hostUsers;
      message = "hostMetadata.users must be a list of non-empty user names.";
    }
  ];

  # Only root and explicitly declared human users may use the Nix daemon.
  # Trusted-users is intentionally left at the NixOS default (root only).
  nix.settings.allowed-users =
    lib.mkBefore (lib.unique (["root"] ++ hostUsers));
}
