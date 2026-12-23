{
  pkgs,
  lib,
  nixosConfigurations,
  persistedPaths,
}: let
  # Con /home en tmpfs, perder una ruta persistida significa perder datos.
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
    then ["${hostName}: falta hosts/${hostName}/persisted-paths.json"]
    else
      report "DEJA DE PERSISTIRSE" (lib.subtractLists actual expected)
      ++ report "sin registrar" (lib.subtractLists expected actual);

  persistedPathsCheck = let
    errors = lib.concatLists (lib.mapAttrsToList persistedPathsErrors nixosConfigurations);
  in
    if errors != []
    then
      throw ''
        La persistencia cambió:
        ${lib.concatStringsSep "\n" errors}
        Si es intencional: make persistence-update, revisa el diff y haz git add.
      ''
    else
      pkgs.runCommand "persisted-paths" {} ''
        touch "$out"
      '';
in
  persistedPathsCheck
