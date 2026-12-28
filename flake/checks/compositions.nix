# Each composition must evaluate with every role combination that has a host.
{
  pkgs,
  lib,
  hostMetadata,
  mkHost,
  discover,
}: let
  hostPerRoles = lib.listToAttrs (map (hostName:
    lib.nameValuePair (lib.concatStringsSep "-" hostMetadata.${hostName}.roles) hostName)
  (lib.reverseList (builtins.attrNames hostMetadata)));

  check = desktop: let
    toplevel = hostName:
      builtins.unsafeDiscardStringContext
      ((mkHost hostName (hostMetadata.${hostName} // {inherit desktop;})).extendModules {
        # Work profiles are already covered by role-boundaries.
        modules = [{specialisation = lib.mkForce {};}];
      }).config.system.build.toplevel.drvPath;
  in
    pkgs.runCommand "composition-${desktop}" {
      evaluated = map toplevel (builtins.attrValues hostPerRoles);
    } ''
      touch "$out"
    '';
in
  lib.listToAttrs (map (name: lib.nameValuePair "composition-${name}" (check name))
    discover.compositions)
