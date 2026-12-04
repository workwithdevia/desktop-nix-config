# Profile: common — NixOS shared across all hosts
{isLaptop, ...}: {
  imports = [
    ../nixos
    ../nixos/desktop
    ../nixos/virtualisation/podman.nix
    ../nixos/secrets
    ../nixos/core/security-cis.nix
    ../nixos/core/luks-tpm.nix
    ../nixos/core/wifi.nix
  ];

  boot.loader.systemd-boot.configurationLimit = 10;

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
}
