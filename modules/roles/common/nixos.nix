# Common role — NixOS shared across all hosts
{
  imports = [
    ../../nixos/core/nix-daemon-access.nix
    ../../nixos
    ../../nixos/virtualisation/podman.nix
    ../../nixos/core/security-cis.nix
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
    enableOpenSSH = true;
    enableFail2ban = true;
  };

  nix.settings = {
    extra-substituters = [
      "https://cache.lantian.pub/lantian"
      "https://nix-cache.duxlabs.dev"
    ];

    extra-trusted-public-keys = [
      "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ="
      "dux-1:lrBykuzHKu9F6WsCbK83C9/uOrfqUY1kflRZtrUcMF0="
    ];

    # Non-trusted daemon clients may use only explicitly approved substituters.
    # This does not grant them trusted-users privileges.
    trusted-substituters = [
      "https://nix-cache.duxlabs.dev"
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
    enable = true; # only enables the policies; Home Manager installs the browser
    extraOpts = {
      BackgroundModeEnabled = false; # no leftover processes after closing the window
      EnableMediaRouter = false; # no constant Chromecast/mDNS scanning
      MetricsReportingEnabled = false;
      PromotionalTabsEnabled = false;
      ShoppingListEnabled = false;

      # Removed on purpose to prioritize speed:
      # HighEfficiencyModeEnabled = true; # discards inactive tabs, which reload when revisited
      # NetworkPredictionOptions = 2;     # disables preloading: slower browsing (but more private)
      # BuiltInDnsClientEnabled = false;  # the internal DNS client is async; forcing the system one does not speed up
    };
  };
}
