{lib, ...}: {
  options.my.desktop.niri.binds = lib.mkOption {
    type = lib.types.lines;
    default = "";
    description = "Shortcuts in KDL; niri only accepts one binds block.";
  };
}
