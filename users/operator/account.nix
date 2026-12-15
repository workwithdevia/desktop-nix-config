{pkgs, ...}: let
  common = import ../common-user/account.nix {inherit pkgs;};
in
  common
  // {
    uid = 1000;
    description = "NixOS Maintainer";
  }
