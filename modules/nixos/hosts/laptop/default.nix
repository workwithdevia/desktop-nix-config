# Host laptop (pc-portatil): punto de entrada de sus módulos.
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

  # GitLab Runner for local CI/CD (tag: pc-portatil)
  services.gitlab-runner-local = {
    enable = true;
    tags = [config.networking.hostName "nixos" "x86_64-linux"];
  };

  environment.systemPackages = with pkgs; [
    iw
    wl-clipboard
  ];
}
