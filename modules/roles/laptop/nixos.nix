# Laptop role: power, language and wireless networking tools.
{pkgs, ...}: {
  imports = [
    ../common/nixos.nix
    ../common/work-modes.nix
    ./power.nix
    ./luks-tpm.nix
    ./locale.nix
  ];

  environment.systemPackages = with pkgs; [
    iw
    wl-clipboard
  ];
}
