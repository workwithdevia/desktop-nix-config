{
  inputs,
  pkgs,
}: let
  upstream =
    inputs.sops-nix.packages.${pkgs.stdenv.hostPlatform.system}.sops-install-secrets;
in
  upstream.overrideAttrs (old: {
    patches =
      (old.patches or [])
      ++ [
        ../patches/sops-nix/decrypt-file-once.patch
      ];
  })
