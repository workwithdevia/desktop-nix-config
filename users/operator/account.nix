{pkgs, ...}: let
  common = import ../../modules/users/admin-account.nix {inherit pkgs;};
in
  common
  // {
    uid = 1000;
    description = "NixOS Maintainer";
  }
