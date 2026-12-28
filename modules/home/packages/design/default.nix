{pkgs, ...}: {
  imports = [
    ./agrolab.nix
  ];

  home.packages = with pkgs; [
    freecad
    gimp
    inkscape
    librecad
  ];
}
