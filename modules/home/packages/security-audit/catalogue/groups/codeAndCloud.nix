# Secrets, dependencies, IaC and containers.
pkgs:
with pkgs; [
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
]
