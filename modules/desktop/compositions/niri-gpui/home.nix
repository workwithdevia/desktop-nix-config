# niri + GPUI glue. Dux keeps running in the background in GPUI sessions, so
# its IPC shortcuts work; only the launcher belongs to GPUI Shell.
{
  config,
  lib,
  ...
}: let
  dux = import ../niri-dux/home.nix {inherit config lib;};
in {
  my.desktop.niri.binds = lib.mkAfter (
    builtins.replaceStrings
    [''Ctrl+D { spawn "dms" "ipc" "call" "spotlight" "toggle"; }'']
    [''Ctrl+D { spawn "gpuishell"; }'']
    (builtins.readFile ../niri-dux/binds.kdl)
  );

  # Cheatsheet picker used by Ctrl+G.
  inherit (dux) xdg;
}
