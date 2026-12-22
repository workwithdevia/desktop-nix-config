# Rol laptop: energía, idioma y herramientas de red inalámbrica.
{pkgs, ...}: {
  imports = [
    ../common/nixos.nix
    ../common/work-modes.nix
    ./power.nix
    ./locale.nix
  ];

  environment.systemPackages = with pkgs; [
    iw
    wl-clipboard
  ];
}
