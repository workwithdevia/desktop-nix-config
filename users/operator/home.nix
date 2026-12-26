{...}: {
  imports = [../../modules/users/admin-home.nix];

  # Personal preferences on top of the host composition.
  my.desktop.dux = {
    theme = "pink";
    lightMode = true;
  };
}
