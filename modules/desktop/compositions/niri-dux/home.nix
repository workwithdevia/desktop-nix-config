# Pegamento niri + Dux: lo único que conoce a ambos componentes.
{lib, ...}: {
  my.desktop.niri.binds = lib.mkAfter (builtins.readFile ./binds.kdl);
}
