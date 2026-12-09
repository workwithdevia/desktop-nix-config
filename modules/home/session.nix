{
  config,
  pkgs,
  ...
}: {
  programs.home-manager.enable = true;
  fonts.fontconfig.enable = true;

  home.sessionVariables = {
    EDITOR = "nvim";
    SOPS_AGE_KEY_FILE = "${config.home.homeDirectory}/.config/sops/age/sshagent-wwd-nix.txt";
    VISUAL = "nvim";
    TERMINAL = "ghostty";
    DEFAULT_TERMINAL = "ghostty";
    XDG_DATA_DIRS = "$GSETTINGS_SCHEMAS_PATH";
    PKG_CONFIG_PATH = "${pkgs.glib.dev}/lib/pkgconfig:${pkgs.gdk-pixbuf.dev}/lib/pkgconfig:${pkgs.gtk3.dev}/lib/pkgconfig:$PKG_CONFIG_PATH";
  };
}
