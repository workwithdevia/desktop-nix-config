{
  programs.zellij = {
    enable = true;
    enableZshIntegration = true;
  };

  # Store a config.kdl file or custom themes
  # in 'modules/home/zellij/config/' and Nix will link them automatically.
  xdg.configFile."zellij" = {
    source = ./config;
    recursive = true;
  };
}
