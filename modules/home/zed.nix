{
  pkgs,
  lib,
  ...
}: {
  programs.zed-editor = {
    enable = true;

    extensions = [
      "nix"
      "toml"
      "elixir"
      "make"
    ];

    userSettings = {
      # ============================================================
      # AI
      # ============================================================
      assistant = {
        enabled = true;
        version = "2";
        default_open_ai_model = null;

        default_model = {
          provider = "zed.dev";
          model = "claude-3-5-sonnet-latest";
        };
      };

      # ============================================================
      # NODE
      # ============================================================
      node = {
        path = lib.getExe pkgs.nodejs;
        npm_path = lib.getExe' pkgs.nodejs "npm";
      };

      # ============================================================
      # GENERAL
      # ============================================================
      hour_format = "hour24";
      auto_update = false;

      # Important for a Neovim-like experience.
      hide_mouse = "on_typing_and_action";

      # Stable cursor without blinking.
      cursor_blink = false;

      # Hide the scrollbar.
      scrollbar = {
        show = "never";
        axes = {
          horizontal = false;
          vertical = false;
        };
      };

      # More Vim-like navigation
      relative_line_numbers = "enabled";

      # Do not allow infinite scrolling below the buffer.
      scroll_beyond_last_line = "off";

      # Keep the cursor near the center.
      vertical_scroll_margin = 8;

      # Do not wrap lines automatically.
      soft_wrap = "none";

      # No rulers
      show_wrap_guides = false;

      # Show whitespace only when needed.
      show_whitespaces = "selection";

      # ============================================================
      # EDITOR / GUTTER
      # ============================================================
      gutter = {
        line_numbers = true;

        # Hide buttons that are usually unnecessary in Vim mode.
        runnables = false;
        breakpoints = true;
        folds = true;

        # Similar to Neovim, with a reasonably stable column width.
        min_line_number_digits = 3;
      };

      # Indentation guides
      indent_guides = {
        enabled = true;
        coloring = "indent_aware";
        background_coloring = "disabled";
      };

      # Do not keep scopes pinned at the top.
      sticky_scroll = {
        enabled = false;
      };

      # ============================================================
      # TERMINAL
      # ============================================================
      terminal = {
        alternate_scroll = "off";
        blinking = "off";
        copy_on_select = false;
        dock = "bottom";

        detect_venv = {
          on = {
            directories = [
              ".env"
              "env"
              ".venv"
              "venv"
            ];

            activate_script = "default";
          };
        };

        env = {
          TERM = "wezterm";
        };

        font_family = "FiraCode Nerd Font";
        font_features = null;
        font_size = null;

        line_height = "comfortable";

        option_as_meta = false;

        button = false;

        shell = "system";

        toolbar = {
          title = false;
        };

        working_directory = "current_project_directory";
      };

      # ============================================================
      # LSP
      # ============================================================
      lsp = {
        rust-analyzer.binary.path_lookup = true;
        nix.binary.path_lookup = true;

        elixir-ls = {
          binary.path_lookup = true;

          settings = {
            dialyzerEnabled = true;
          };
        };
      };

      # ============================================================
      # LANGUAGES
      # ============================================================
      languages = {
        "Elixir" = {
          language_servers = [
            "!lexical"
            "elixir-ls"
            "!next-ls"
          ];

          format_on_save.external = {
            command = "mix";

            arguments = [
              "format"
              "--stdin-filename"
              "{buffer_path}"
              "-"
            ];
          };
        };

        "HEEX" = {
          language_servers = [
            "!lexical"
            "elixir-ls"
            "!next-ls"
          ];

          format_on_save.external = {
            command = "mix";

            arguments = [
              "format"
              "--stdin-filename"
              "{buffer_path}"
              "-"
            ];
          };
        };
      };

      # ============================================================
      # VIM
      # ============================================================
      vim_mode = true;

      vim = {
        # Always start in NORMAL mode.
        default_mode = "normal";

        # System clipboard, as in Neovim.
        use_system_clipboard = "always";

        # Search with smartcase.
        use_smartcase_find = true;

        # Regex search with /.
        use_regex_search = true;

        # :s/foo/bar replaces all matches.
        gdefault = true;

        # Relative line numbers in NORMAL and absolute numbers in INSERT.
        toggle_relative_line_numbers = true;

        # Brief feedback after yank.
        highlight_on_yank_duration = 100;
      };

      # ============================================================
      # KEYMAP
      # ============================================================
      # Set this to "None" to build everything from
      # Vim/Zed keybindings, but VSCode retains some useful shortcuts.
      base_keymap = "VSCode";

      # ============================================================
      # DIRenv
      # ============================================================
      load_direnv = "shell_hook";

      # ============================================================
      # THEME
      # ============================================================
      theme = {
        mode = "system";
        light = "One Light";
        dark = "One Dark";
      };

      # ============================================================
      # FONTS
      # ============================================================
      ui_font_size = 16;
      buffer_font_size = 16;
    };
  };
}
