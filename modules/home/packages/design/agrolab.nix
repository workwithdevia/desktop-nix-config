{pkgs, ...}: {
  home.packages = with pkgs; [
    # ----------------------------------------
    # Python environment manager
    # ----------------------------------------
    uv
    python313

    # ----------------------------------------
    # Scientific tools
    # ----------------------------------------
    graphviz
    sqlite

    # ----------------------------------------
    # CAD / visualization
    # ----------------------------------------
    freecad
    godot_4_5
  ];

  # ------------------------------------------
  # AgroLab environment
  # ------------------------------------------

  home.sessionVariables = {
    AGROLAB_ROOT = "/agrolab";

    AGROLAB_WORKSPACES = "/agrolab/workspaces";
    AGROLAB_CACHE = "/agrolab/cache";
    AGROLAB_TMP = "/agrolab/tmp";
    AGROLAB_DATASETS = "/agrolab/datasets";
    AGROLAB_EXPERIMENTS = "/agrolab/experiments";
    AGROLAB_ASSETS = "/agrolab/assets";

    UV_PYTHON = "${pkgs.python313}/bin/python3.13";
    UV_PYTHON_DOWNLOADS = "never";

    UV_CACHE_DIR = "/agrolab/cache/uv";
  };
}
