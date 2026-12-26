{
  pkgs,
  lib,
  nixosConfigurations,
  persistedPaths,
}: let
  # With /home on tmpfs, losing a persisted path means losing data.
  persistedPathsErrors = hostName: host: let
    snapshot = ../hosts + "/${hostName}/persisted-paths.json";
    flatten = paths:
      lib.concatLists (lib.mapAttrsToList (root: kinds:
          lib.concatLists (lib.mapAttrsToList (kind: map (path: "${root} ${kind} ${path}")) kinds))
        paths);
    expected = flatten (lib.importJSON snapshot);
    actual = flatten (persistedPaths host.config);
    report = title: paths:
      map (path: "${hostName}: ${title}: ${path}") paths;
  in
    if !(builtins.pathExists snapshot)
    then ["${hostName}: missing hosts/${hostName}/persisted-paths.json"]
    else
      report "NO LONGER PERSISTED" (lib.subtractLists actual expected)
      ++ report "not recorded" (lib.subtractLists expected actual);

  persistedPathsCheck = let
    errors = lib.concatLists (lib.mapAttrsToList persistedPathsErrors nixosConfigurations);
  in
    if errors != []
    then
      throw ''
        Persistence changed:
        ${lib.concatStringsSep "\n" errors}
        If intentional: make persistence-update, review the diff and git add.
      ''
    else
      pkgs.runCommand "persisted-paths" {} ''
        touch "$out"
      '';
in
  persistedPathsCheck
