{
  lib,
  pkgs,
  ...
}: let
  configDir = ./config;
  initFile = ./config/init.lua;
in {
  programs.neovim = {
    enable = true;

    # Set Neovim as the system's default editor (git, visudo, etc.).
    defaultEditor = true;

    # Create automatic aliases for familiar commands.
    viAlias = true;
    vimAlias = true;

    # Home Manager generates ~/.config/nvim/init.lua itself, so our init.lua is
    # appended there instead of being linked (avoids the recursive-link conflict).
    initLua = builtins.readFile initFile;
  };

  # 1. Inject configuration
  # Link everything in ./config to ~/.config/nvim/ except init.lua (see above).
  xdg.configFile."nvim" = {
    source = lib.fileset.toSource {
      root = configDir;
      fileset = lib.fileset.difference configDir initFile;
    };
    recursive = true;
  };

  # 2. Ecosystem dependencies
  # Modern Neovim (LSP, Treesitter, Telescope) requires external tools.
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
