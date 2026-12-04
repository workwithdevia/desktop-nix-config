{pkgs, ...}: {
  home.packages = with pkgs; [
    drawio
    freecad
    gimp
    inkscape
    librecad
  ];
}
