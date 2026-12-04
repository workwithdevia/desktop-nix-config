{
  inputs,
  pkgs,
  ...
}: {
  home.packages = with pkgs; [
    (python314.withPackages (ps: [
      ps.marimo
      ps.pytest
    ]))
    sqlite
    uv
    cargo
    rustc
    rustfmt
    clippy
    typst
  ];

  programs.devenv.enable = true;
}
