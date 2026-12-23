{lib, ...}: {
  options.my.desktop.niri.binds = lib.mkOption {
    type = lib.types.lines;
    default = "";
    description = "Atajos en KDL; niri solo admite un bloque binds.";
  };
}
