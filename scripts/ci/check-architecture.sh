#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || {
  echo "Ejecuta dentro del repositorio." >&2; exit 1
}
cd "$ROOT"
fail=0
if grep -RInE 'builtins\.readFile[[:space:]]+config\.sops\.defaultSopsFile' modules/home --include='*.nix'; then
  echo "ERROR: un módulo Home Manager inspecciona el YAML SOPS durante evaluación." >&2
  fail=1
fi
if grep -RInE '^Image=.*:latest([[:space:]]|$)' modules/home --include='*.container'; then
  echo "ERROR: Quadlet utiliza una etiqueta latest mutable." >&2
  fail=1
fi
if grep -RInE '^Image=' modules/home --include='*.container' | grep -v '@sha256:'; then
  echo "ERROR: Quadlet sin digest SHA-256." >&2
  fail=1
fi
if [[ -f modules/nixos/services/gitlab-runner.nix ]] && grep -q 'User = "root"' modules/nixos/services/gitlab-runner.nix; then
  echo "ADVERTENCIA: GitLab Runner todavía ejecuta el servicio como root; requiere una migración separada del modelo de deploy." >&2
fi
((fail == 0)) || exit 1
echo "OK: guardrails de secretos en evaluación e imágenes por digest."
