{pkgs}: {
  gpu-remote-readonly =
    pkgs.runCommand "gpu-remote-readonly-tests" {
      nativeBuildInputs = [pkgs.python3];
    } ''
      cp -r ${../../modules/home/packages/security-audit/gpu-remote} gpu-remote
      chmod -R u+w gpu-remote
      cd gpu-remote
      python -m unittest discover -v
      touch "$out"
    '';

  repository-quality =
    pkgs.runCommand "repository-quality" {
      nativeBuildInputs = [pkgs.alejandra pkgs.statix pkgs.deadnix pkgs.gitleaks];
      src = ../../.;
    } ''
      mkdir source
      cp -R "$src"/. source/
      chmod -R u+w source
      cd source
      alejandra --check .
      statix check .
      deadnix --fail .
      gitleaks dir --redact --no-banner .
      touch "$out"
    '';
}
