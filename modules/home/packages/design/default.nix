{pkgs, ...}: {
  imports = [
    ./agrolab.nix
  ];

  home.packages = with pkgs; [
    drawio
    freecad
    gimp
    inkscape
    librecad
  ];
}
