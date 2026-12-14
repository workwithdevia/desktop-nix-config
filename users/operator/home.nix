{
  imports = [./secrets.nix];
  programs.git.settings.user = {
    name = "NixOS Maintainer";
    email = "nixos@example.invalid";
  };
}
