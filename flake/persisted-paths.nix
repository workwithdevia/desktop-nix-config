# Rutas persistidas de un host (sistema y usuarios), ordenadas por raíz.
{lib}: config: let
  sorted = lib.sort builtins.lessThan;
in
  lib.mapAttrs (_: root: let
    owners = [root] ++ builtins.attrValues root.users;
  in {
    directories = sorted (lib.concatMap (o: map (d: d.dirPath) o.directories) owners);
    files = sorted (lib.concatMap (o: map (f: f.filePath) o.files) owners);
  })
  config.environment.persistence
