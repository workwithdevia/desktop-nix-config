{hostMetadata, ...}: {
  # ============================================================
  # AGROLAB: working directories on the NVMe
  # ============================================================

  systemd.tmpfiles.rules = let
    owner = hostMetadata.primaryUser;
  in
    map (dir: "d ${dir} 0750 ${owner} users -") [
      "/agrolab"
      "/agrolab/workspaces"
      "/agrolab/cache"
      "/agrolab/tmp"
      "/agrolab/datasets"
      "/agrolab/experiments"
      "/agrolab/assets"
    ];
}
