{lib, ...}: {
  my.desktop.niri.binds = lib.mkAfter ''
    Ctrl+D { spawn "gpuishell"; }
  '';
}
