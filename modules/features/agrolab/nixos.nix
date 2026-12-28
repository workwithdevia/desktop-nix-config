{
  lib,
  hostMetadata,
  ...
}: let
  cfg = hostMetadata.settings.agrolab;
  owner = hostMetadata.primaryUser;
in
  lib.mkIf hostMetadata.features.agrolab {
    systemd.tmpfiles.rules =
      map (dir: "d ${dir} 0750 ${owner} users -")
      ([cfg.root] ++ map (name: "${cfg.root}/${name}") cfg.directories);
  }
