# Host laptop (laptop): punto de entrada de sus módulos.
{
  config,
  pkgs,
  ...
}: {
  imports = [
    ../../services/gitlab-runner.nix

    ./power.nix
    ./locale.nix
  ];

  # GitLab Runner for local CI/CD (tag: laptop)
  environment.systemPackages = with pkgs; [
    iw
    wl-clipboard
  ];
}
