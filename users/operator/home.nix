{...}: {
  imports = [../common-user/home.nix];

  # Personal preferences on top of the host composition.
  my.desktop.dux = {
    theme = "pink";
    lightMode = true;
  };
}
