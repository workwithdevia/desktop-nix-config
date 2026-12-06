# Host laptop (pc-portatil): punto de entrada de sus módulos.
{pkgs, ...}: {
  imports = [
    ../../services/gitlab-runner.nix
    ./power.nix
    ./locale.nix
  ];

  my.wifiMonitor = {
    enable = true;
    interface = "wlp2s0";
  };

  # GitLab Runner for local CI/CD (tag: pc-portatil)
  services.gitlab-runner-local = {
    enable = true;
    tags = ["pc-portatil" "nixos" "x86_64-linux"];
  };

  environment.systemPackages = with pkgs; [
    iw
    wl-clipboard
  ];
}
