# Desktop role: only what belongs to the form factor.
{pkgs, ...}: {
  imports = [./locale.nix];

  security.rtkit.enable = true;

  environment.systemPackages = with pkgs; [
    fuzzel
    slurp
  ];
}
