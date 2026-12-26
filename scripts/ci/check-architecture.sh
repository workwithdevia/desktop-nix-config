#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || {
  echo "Run this inside the repository." >&2
  exit 1
}
cd "$ROOT"
fail=0
if grep -RInE 'builtins\.readFile[[:space:]]+config\.sops\.defaultSopsFile' modules/home --include='*.nix'; then
  echo "ERROR: a Home Manager module inspects the SOPS YAML during evaluation." >&2
  fail=1
fi
if grep -RInE '^Image=.*:latest([[:space:]]|$)' modules/home --include='*.container'; then
  echo "ERROR: a Quadlet uses a mutable latest tag." >&2
  fail=1
fi
if grep -RInE '^Image=' modules/home --include='*.container' | grep -v '@sha256:'; then
  echo "ERROR: Quadlet without a SHA-256 digest." >&2
  fail=1
fi
if [[ -f modules/features/gitlabRunner/nixos.nix ]] && grep -q 'User = "root"' modules/features/gitlabRunner/nixos.nix; then
  echo "WARNING: GitLab Runner still runs the service as root; it needs a separate migration of the deploy model." >&2
fi
((fail == 0)) || exit 1
echo "OK: guardrails for secrets during evaluation and images pinned by digest."
