{
  inputs,
  pkgs,
  ...
}: {
  home.packages = with pkgs; [
    python3Packages.marimo
    python3Packages.pytest
    cargo
    rustc
    rustfmt
    clippy
    typst
    mold
    sccache
  ];
}
