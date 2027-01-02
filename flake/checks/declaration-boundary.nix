# Declaration roots may contain only host Disko layouts and their root flake.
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
  hostsRoot = declarations + "/hosts";
  hostEntries =
    if builtins.pathExists hostsRoot
    then builtins.readDir hostsRoot
    else {};
  diskoRoots = lib.filter builtins.pathExists (
    map (host: hostsRoot + "/${host}/disko")
    (lib.filter (host: hostEntries.${host} == "directory") (builtins.attrNames hostEntries))
  );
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
  allowedNixFiles =
    lib.optional (!isCoreRoot) (toString (declarations + "/flake.nix"))
    ++ map toString (
      lib.filter (path: lib.hasSuffix ".nix" (toString path))
      (lib.concatMap filesUnder diskoRoots)
    );
  forbiddenNixFiles =
    lib.filter (path: lib.hasSuffix ".nix" (toString path))
    nixFiles;
  unexpectedNixFiles =
    lib.filter (path: !(lib.elem (toString path) allowedNixFiles))
    forbiddenNixFiles;
in
  assert unexpectedNixFiles
  == []
  || throw "Nix code is allowed only in the declarations flake.nix and hosts/<host>/disko/: ${lib.concatMapStringsSep ", " toString unexpectedNixFiles}";
  assert outsideModuleRoot == [] || throw "module manifests must be loaded from modules/";
    pkgs.runCommand "declaration-module-boundary" {} ''
      touch "$out"
    ''
