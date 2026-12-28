# With /home on tmpfs, losing a persisted path means losing data.
{
  pkgs,
  lib,
  nixosConfigurations,
  persistedPaths,
  declarations,
}: let
  errorsOf = hostName: host: let
    snapshot = declarations + "/hosts/${hostName}/persisted-paths.json";
    flatten = paths:
      lib.concatLists (lib.mapAttrsToList (root: kinds:
        lib.concatLists (lib.mapAttrsToList (kind: map (path: "${root} ${kind} ${path}")) kinds))
      paths);
    expected = flatten (lib.importJSON snapshot);
    actual = flatten (persistedPaths host.config);
    report = title: map (path: "${hostName}: ${title}: ${path}");
  in
    if !(builtins.pathExists snapshot)
    then ["${hostName}: missing hosts/${hostName}/persisted-paths.json"]
    else
      report "NO LONGER PERSISTED" (lib.subtractLists actual expected)
      ++ report "not recorded" (lib.subtractLists expected actual);

  errors = lib.concatLists (lib.mapAttrsToList errorsOf nixosConfigurations);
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
    ''
