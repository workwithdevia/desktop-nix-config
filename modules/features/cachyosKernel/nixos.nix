{
  pkgs,
  inputs,
  lib,
  hostMetadata,
  ...
}:
lib.mkIf hostMetadata.features.cachyosKernel {
  nixpkgs.overlays = [
    inputs.nix-cachyos-kernel.overlays.pinned
  ];

  boot.kernelPackages =
    pkgs.cachyosKernels.linuxPackages-cachyos-latest-lto-x86_64-v3;
}
