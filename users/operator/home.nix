{...}: {
  imports = [../common-user/home.nix];

  # Preferencias personales sobre la composición del host.
  my.desktop.dux = {
    theme = "pink";
    lightMode = true;
  };
}
