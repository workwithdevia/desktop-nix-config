# Always imported, whatever roles a host declares.
{
  nixos = [./nixos.nix ./work-modes.nix];
  home = [./home.nix];
}
