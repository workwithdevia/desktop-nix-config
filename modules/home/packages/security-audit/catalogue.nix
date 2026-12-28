# Tool catalogue (data only).
pkgs:
with pkgs; {
  groups = {
    # Reconnaissance / OSINT
    recon = [amass dnsrecon dnsx httpx katana rustscan subfinder whatweb];

    web = [caido-desktop feroxbuster ffuf gobuster mitmproxy nikto nuclei sqlmap wpscan];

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

    activeDirectory = [bloodhound-py enum4linux-ng evil-winrm python3Packages.impacket kerbrute responder];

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

    exploitation = [exploitdb metasploit];

    reversing = [aflplusplus binwalk checksec gdb radare2];

    forensics = [exiftool foremost sleuthkit steghide volatility3 yara];

    mobile = [apktool frida-tools jadx];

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

    defense = [clamav lynis suricata termshark zeek];
  };

  # burpsuite is unfree: it requires allowUnfree or a predicate.
  heavy = [cutter ghidra kismet zap];
}
