# hosts/ and users/ must work on their own, as a separate repository would.
{
  pkgs,
  lib,
  declarations,
  hostMetadata,
  hostsFor,
}: let
  copy = builtins.path {
    name = "declarations";
    path = declarations;
    filter = path: _: let
      relative = lib.removePrefix "${toString declarations}/" path;
    in
      builtins.elem (builtins.head (lib.splitString "/" relative))
      ["hosts" "users" "identities"];
  };
  external = hostsFor copy;
  first = builtins.head (builtins.attrNames hostMetadata);
  drvPath =
    builtins.unsafeDiscardStringContext
    external.nixosConfigurations.${first}.config.system.build.toplevel.drvPath;
  normalize = hosts:
    lib.mapAttrs (_: host:
      host
      // {
        userSettings = lib.mapAttrs (_: user:
          user
          // {
            sops = builtins.removeAttrs user.sops ["descriptorPath"];
          })
        host.userSettings;
      })
    hosts;
in
  assert normalize external.hostMetadata == normalize hostMetadata || throw "external declarations differ";
    pkgs.runCommand "external-declarations" {evaluated = drvPath;} ''
      touch "$out"
    ''
