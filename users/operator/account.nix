{pkgs}: {
  uid = 1000;
  isNormalUser = true;
  description = "NixOS Maintainer";
  extraGroups = [
    "networkmanager"
    "wheel"
    "audio"
    "dialout"
    "uucp"
    "video"
    "render"
  ];
  shell = pkgs.zsh;
  openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFDOoIWIxsJVrYb9JJhHRZBBpza8jEbj/vKu/pOXh9iR nixos-host"
  ];
}
