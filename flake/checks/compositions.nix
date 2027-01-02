# Every compositor/shell pair, plus the dual-compositor sessions, must evaluate.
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

  individual =
    lib.concatMap (
      compositor:
        map (shell: {
          name = "${compositor}-${shell}";
          desktop = {
            compositors = [compositor];
            inherit shell;
          };
        })
        discover.desktopShells
    )
    discover.desktopCompositors;

  combined =
    map (shell: {
      name = "sway-niri-${shell}";
      desktop = {
        compositors = ["sway" "niri"];
        inherit shell;
      };
    })
    discover.desktopShells;

  selections = individual ++ combined;

  check = selection: let
    toplevel = hostName: let
      metadata = hostMetadata.${hostName};
    in
      builtins.unsafeDiscardStringContext
      ((mkHost hostName (metadata
        // {
          desktop = metadata.desktop // selection.desktop;
        })).extendModules {
        # Work profiles are already covered by role-boundaries.
        modules = [{specialisation = lib.mkForce {};}];
      }).config.system.build.toplevel.drvPath;
  in
    pkgs.runCommand "composition-${selection.name}" {
      evaluated = map toplevel (builtins.attrValues hostPerRoles);
    } ''
      touch "$out"
    '';
in
  lib.listToAttrs (map (
      selection:
        lib.nameValuePair "composition-${selection.name}" (check selection)
    )
    selections)
