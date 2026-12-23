# Rol común — NixOS shared across all hosts
{isLaptop, ...}: {
  imports = [
    ../../nixos/core/nix-daemon-access.nix
    ../../nixos
    ../../nixos/virtualisation/podman.nix
    ../../nixos/core/security-cis.nix
    ../../nixos/core/luks-tpm.nix
    ../../nixos/core/wifi.nix
    ./keyboard.nix
  ];

  boot.loader.systemd-boot.configurationLimit = 10;
  boot.loader.grub.configurationLimit = 10;

  # Base hardening for all hosts.
  my.security = {
    enableAppArmor = true;
    enableKernelHardening = true;
    enableFirewallStrict = true;
    # Enable auditd only on desktops (lower battery overhead on the laptop).
    enableAuditd = !isLaptop;
    enableOpenSSH = true;
    enableFail2ban = true;
  };

  nix.settings = {
    extra-substituters = [
      "https://cache.lantian.pub/lantian"
    ];

    extra-trusted-public-keys = [
      "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ="
    ];
  };

  services.bootvine = {
    enable = true;
    # Optional: view all options with `bootvine defaults --format nix`.
    settings = {
      timing.keep-final-frame-for = "500ms";
    };
  };

  programs.chromium = {
    enable = true; # solo activa las policies; el navegador lo instala Home Manager
    extraOpts = {
      BackgroundModeEnabled = false; # sin procesos residuales al cerrar la ventana
      EnableMediaRouter = false; # sin escaneo constante de Chromecast/mDNS
      MetricsReportingEnabled = false;
      PromotionalTabsEnabled = false;
      ShoppingListEnabled = false;

      # Quitadas a propósito para priorizar velocidad:
      # HighEfficiencyModeEnabled = true; # descarta pestañas inactivas, recargan al volver
      # NetworkPredictionOptions = 2;     # apaga la precarga: navegación más lenta (pero más privada)
      # BuiltInDnsClientEnabled = false;  # el cliente DNS interno es asíncrono; forzar el del sistema no acelera
    };
  };
}
