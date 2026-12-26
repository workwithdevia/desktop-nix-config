# niri + Dux glue: the only place that knows both components.
{lib, ...}: {
  my.desktop.niri.binds = lib.mkAfter (builtins.readFile ./binds.kdl);
}
