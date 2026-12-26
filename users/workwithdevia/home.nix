{...}: {
  imports = [../../modules/users/admin-home.nix];

  programs.git.settings.user = {
    name = "Jorge Devia";
    email = "workwithdevia@gmail.com";
  };
}
