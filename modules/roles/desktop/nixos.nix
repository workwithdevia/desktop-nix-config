# Desktop role: only what belongs to the form factor. The composition provides the desktop environment.
{
  inputs,
  pkgs,
  system,
  ...
}: {
  imports = [
    ../common/nixos.nix
    ../common/work-modes.nix
    ../../nixos/services/droidcam.nix
    ./udev.nix
    ./locale.nix
  ];

  # auditd stays off on battery-powered roles.
  my.security.enableAuditd = true;

  services.droidcam-client.enable = true;

  security.rtkit.enable = true;

  environment.systemPackages = with pkgs; [
    fuzzel
    slurp
    inputs.winapps.packages.${system}.winapps
    inputs.winapps.packages.${system}.winapps-launcher
  ];
}
