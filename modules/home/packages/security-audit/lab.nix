# Local practice lab (Quadlets).
{
  xdg.configFile = {
    "containers/systemd/security-audit-lab.network".source = ./lab/security-audit-lab.network;
    "containers/systemd/security-audit-juice-shop.container".source = ./lab/security-audit-juice-shop.container;
    "containers/systemd/security-audit-dvwa.container".source = ./lab/security-audit-dvwa.container;
  };
}
