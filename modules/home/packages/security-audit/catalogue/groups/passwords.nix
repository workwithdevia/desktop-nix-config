# Password auditing. pocl lets hashcat run on the CPU.
pkgs:
with pkgs; [
  cewl
  crunch
  hashcat
  pocl
  hashid
  hydra
  john
  seclists
]
