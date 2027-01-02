# Declaration roots are data only; Nix manifests come from modules/.
{
  pkgs,
  lib,
  declarations,
}: let
  discover = import ../discover.nix {inherit lib;};
  manifests = lib.concatMap builtins.attrValues [discover.features discover.roles discover.profiles];
  moduleRoot = "${toString ../../modules}/";
  outsideModuleRoot =
    builtins.filter (
      manifest: !(lib.hasPrefix moduleRoot (toString manifest.dir))
    )
    manifests;
  coreRoot = ../..;
  isCoreRoot = toString declarations == toString coreRoot;
  declarationRoots = lib.filter builtins.pathExists [
    (declarations + "/hosts")
    (declarations + "/users")
    (declarations + "/identities")
  ];
  filesUnder = directory: let
    entries = builtins.readDir directory;
  in
    lib.concatMap (
      name: let
        path = directory + "/${name}";
      in
        if entries.${name} == "directory"
        then filesUnder path
        else [path]
    )
    (builtins.attrNames entries);
  nixFiles =
    if isCoreRoot
    then lib.concatMap filesUnder declarationRoots
    else filesUnder declarations;
  allowedNixFiles = lib.optional (!isCoreRoot) (toString (declarations + "/flake.nix"));
  forbiddenNixFiles =
    lib.filter (path: lib.hasSuffix ".nix" (toString path))
    nixFiles;
  unexpectedNixFiles =
    lib.filter (path: !(lib.elem (toString path) allowedNixFiles))
    forbiddenNixFiles;
in
  assert unexpectedNixFiles
  == []
  || throw "Nix code is not allowed in declaration data except for the root flake.nix: ${lib.concatMapStringsSep ", " toString unexpectedNixFiles}";
  assert outsideModuleRoot == [] || throw "module manifests must be loaded from modules/";
    pkgs.runCommand "declaration-module-boundary" {} ''
      touch "$out"
    ''
