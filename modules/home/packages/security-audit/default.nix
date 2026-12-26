{
  config,
  hostMetadata,
  lib,
  pkgs,
  ...
}: let
  # Set to true to include tools with large closures.
  withHeavyTools = true;
  c2Frameworks = [];
  runpodApiKeyPath =
    if config.my.security.runpodReadOnlyApi.enable
    then config.sops.secrets."runpod-api-key".path
    else "/run/runpod-api-disabled";
  saladApiKeyPath =
    if config.my.security.saladReadOnlyApi.enable
    then config.sops.secrets."salad-api-key".path
    else "/run/salad-api-disabled";

  labConfigFiles = {
    "containers/systemd/security-audit-lab.network".source = ./lab/security-audit-lab.network;
    "containers/systemd/security-audit-juice-shop.container".source = ./lab/security-audit-juice-shop.container;
    "containers/systemd/security-audit-dvwa.container".source = ./lab/security-audit-dvwa.container;
  };
  gpuRemote = pkgs.callPackage ./gpu-remote/package.nix {
    apiKeyPath = runpodApiKeyPath;
    inherit saladApiKeyPath;
  };

  groups = with pkgs; {
    # Reconnaissance / OSINT
    recon = [
      amass
      dnsrecon
      dnsx
      httpx
      katana
      rustscan
      subfinder
      theharvester
      whatweb
    ];

    web = [
      caido-desktop
      feroxbuster
      ffuf
      gobuster
      mitmproxy
      nikto
      nuclei
      sqlmap
      wpscan
    ];

    network = [
      aircrack-ng
      bettercap
      chisel
      hcxtools
      netcat-openbsd
      python3Packages.scapy
      socat
      tcpdump
      testssl
      wireshark-cli
    ];

    activeDirectory = [
      bloodhound-py
      enum4linux-ng
      evil-winrm
      python3Packages.impacket
      kerbrute
      netexec
      responder
      smbmap
    ];

    passwords = [
      cewl
      crunch
      hashcat
      pocl # OpenCL runtime so hashcat uses the CPU when there is no GPU
      hashid
      hydra
      john
      seclists
    ];

    exploitation = [
      exploitdb
      metasploit
    ];

    reversing = [
      aflplusplus
      binwalk
      checksec
      gdb
      radare2
    ];

    forensics = [
      exiftool
      foremost
      sleuthkit
      steghide
      volatility3
      yara
    ];

    mobile = [
      apktool
      frida-tools
      jadx
    ];

    # Secrets, dependencies, IaC, and containers
    codeAndCloud = [
      dockle
      gitleaks
      grype
      kics
      kube-linter
      kube-score
      kube-bench
      kubescape
      osv-scanner
      prowler
      semgrep
      syft
      trivy
      trufflehog
    ];

    defense = [
      clamav
      lynis
      suricata
      termshark
      zeek
    ];
  };

  heavy = with pkgs; [
    cutter
    ghidra
    kismet
    zap
    # burpsuite is unfree: it requires allowUnfree or a predicate.
  ];
in {
  imports = [./wordlists.nix];

  options.my.security = {
    runpodReadOnlyApi.enable =
      lib.mkEnableOption "read-only Runpod account and catalog queries";
    saladReadOnlyApi.enable =
      lib.mkEnableOption "read-only Salad GPU catalog and pricing queries";
    enableC2Frameworks =
      lib.mkEnableOption "C2 frameworks (none are currently packaged)";
  };

  config = {
    sops.secrets = lib.mkMerge [
      (lib.mkIf config.my.security.runpodReadOnlyApi.enable {
        "runpod-api-key".mode = "0400";
      })
      (lib.mkIf config.my.security.saladReadOnlyApi.enable {
        "salad-api-key".mode = "0400";
      })
    ];
    my.security.runpodReadOnlyApi.enable = lib.mkDefault (hostMetadata.features.gpuRemote or false);
    my.security.saladReadOnlyApi.enable = lib.mkDefault (hostMetadata.features.gpuRemote or false);

    home.packages = lib.unique (
      lib.concatLists (lib.attrValues groups)
      ++ lib.optionals withHeavyTools heavy
      ++ lib.optionals config.my.security.enableC2Frameworks c2Frameworks
      ++ [gpuRemote]
    );

    xdg.configFile = labConfigFiles;

    # Wordlist path for ffuf, gobuster, etc.
    home.sessionVariables.SECLISTS = "${pkgs.seclists}/share/wordlists/seclists";

    # pocl is installed in the user profile, not in /run/opengl-driver,
    # so the ICD loader does not find it without this variable.
    home.sessionVariables.OCL_ICD_VENDORS = "${pkgs.pocl}/etc/OpenCL/vendors/";
  };
}
