# AgroLab tools. The root directory follows [settings.agrolab] in host.toml.
{
  pkgs,
  hostMetadata,
  ...
}: let
  root = hostMetadata.settings.agrolab.root or "/agrolab";
in {
  home.packages = with pkgs; [
    graphviz
    freecad
    godot_4_5
  ];

  home.sessionVariables = {
    AGROLAB_ROOT = root;

    AGROLAB_WORKSPACES = "${root}/workspaces";
    AGROLAB_CACHE = "${root}/cache";
    AGROLAB_TMP = "${root}/tmp";
    AGROLAB_DATASETS = "${root}/datasets";
    AGROLAB_EXPERIMENTS = "${root}/experiments";
    AGROLAB_ASSETS = "${root}/assets";

    UV_PYTHON = "${pkgs.python313}/bin/python3.13";
    UV_PYTHON_DOWNLOADS = "never";

    UV_CACHE_DIR = "${root}/cache/uv";
  };
}
