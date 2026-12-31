{lib, ...}: {
  options.my.desktop.niri = {
    binds = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "Shortcuts in KDL; niri only accepts one binds block.";
    };
    columnWidth = lib.mkOption {
      type = lib.types.numbers.between 0.1 1.0;
      default = 0.8;
      description = "Width of new columns, as a proportion of the output.";
    };
  };
}
