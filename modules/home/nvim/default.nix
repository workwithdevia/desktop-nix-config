{pkgs, ...}: {
  programs.neovim = {
    enable = true;

    # Set Neovim as the system's default editor (git, visudo, etc.).
    defaultEditor = true;

    # Create automatic aliases for familiar commands.
    viAlias = true;
    vimAlias = true;
  };

  # 1. Inject configuration
  # Tell Nix to use the 'config' directory alongside this file.
  # and link it safely to ~/.config/nvim/.
  xdg.configFile."nvim" = {
    source = ./config;
    recursive = true;
  };

  # 2. Ecosystem dependencies
  # Modern Neovim (LSP, Treesitter, Telescope) requires external tools.
  # installed system-wide to work correctly.
  home.packages = with pkgs; [
    gcc # C compiler (required by nvim-treesitter)
    ripgrep # Very fast text search (required by Telescope)
    fd # Alternative to 'find' (required by Telescope)
    wl-clipboard # Clipboard support in Wayland environments (such as Sway)

    # Basic LSP servers (add those you use for programming).
    lua-language-server
    nil # LSP for the Nix language
  ];
}
