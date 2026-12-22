{
  pkgs,
  lib,
  ...
}: {
  programs.zed-editor = {
    enable = true;

    # Mantener settings.json completamente declarativo.
    mutableUserSettings = false;

    extensions = [
      "nix"
      "toml"
      "elixir"
      "make"
    ];

    # Binarios disponibles para Zed y sus servidores LSP.
    extraPackages = with pkgs; [
      nixd
      alejandra
      nodejs
      beamPackages.elixir-ls
    ];

    userSettings = {
      # ============================================================
      # AI
      # ============================================================

      assistant = {
        enabled = false;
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

      hide_mouse = "on_typing_and_action";

      # Cursor.
      cursor_blink = true;
      cursor_shape = "bar";

      # Scrollbar.
      scrollbar = {
        show = "never";

        axes = {
          horizontal = false;
          vertical = false;
        };
      };

      # Vim-like navigation.
      relative_line_numbers = "enabled";

      scroll_beyond_last_line = "off";
      vertical_scroll_margin = 8;

      # Word wrap.
      soft_wrap = "editor_width";

      # Rulers.
      show_wrap_guides = true;
      wrap_guides = [
        80
        120
      ];

      # Whitespace.
      show_whitespaces = "all";

      # Editor behavior.
      mouse_wheel_zoom = true;
      auto_indent_on_paste = true;

      tab_size = 2;
      hard_tabs = false;

      # Formatting.
      format_on_save = "on";

      code_actions_on_format = {
        "source.organizeImports" = true;
      };

      # Bracket guides.
      colorize_brackets = true;

      # ============================================================
      # EDITOR / GUTTER
      # ============================================================

      gutter = {
        line_numbers = true;

        runnables = false;
        breakpoints = true;
        folds = true;

        min_line_number_digits = 3;
      };

      indent_guides = {
        enabled = true;
        coloring = "indent_aware";
        background_coloring = "disabled";
      };

      sticky_scroll = {
        enabled = false;
      };

      minimap = {
        show = "never";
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
          TERM = "ghostty";
        };

        font_family = "JetBrainsMono Nerd Font Mono";
        font_features = null;
        font_size = null;

        line_height = "comfortable";

        option_as_meta = false;

        button = false;

        # Zsh de NixOS.
        shell = {
          with_arguments = {
            program = "/run/current-system/sw/bin/zsh";
            args = [
              "--login"
            ];
          };
        };

        toolbar = {
          title = false;
        };

        working_directory = "current_project_directory";
      };

      # ============================================================
      # LSP
      # ============================================================

      lsp = {
        nixd = {
          binary = {
            path_lookup = true;
          };
        };

        "elixir-ls" = {
          settings = {
            dialyzerEnabled = true;
          };
        };
      };

      # ============================================================
      # LANGUAGES
      # ============================================================

      languages = {
        # ----------------------------------------------------------
        # NIX
        # ----------------------------------------------------------

        Nix = {
          language_servers = [
            "nixd"
            "!nil"
          ];

          formatter = {
            external = {
              command = "alejandra";

              arguments = [
                "--quiet"
                "--"
              ];
            };
          };

          format_on_save = "on";
        };

        # ----------------------------------------------------------
        # ELIXIR
        # ----------------------------------------------------------

        Elixir = {
          language_servers = [
            "elixir-ls"
            "!expert"
            "!dexter"
            "!lexical"
            "!next-ls"
          ];

          formatter = {
            external = {
              command = "mix";

              arguments = [
                "format"
                "--stdin-filename"
                "{buffer_path}"
                "-"
              ];
            };
          };

          format_on_save = "on";
        };

        # ----------------------------------------------------------
        # HEEX
        # ----------------------------------------------------------

        HEEx = {
          language_servers = [
            "elixir-ls"
            "!expert"
            "!dexter"
            "!lexical"
            "!next-ls"
          ];

          formatter = {
            external = {
              command = "mix";

              arguments = [
                "format"
                "--stdin-filename"
                "{buffer_path}"
                "-"
              ];
            };
          };

          format_on_save = "on";
        };
      };

      # ============================================================
      # VIM
      # ============================================================

      vim_mode = true;

      vim = {
        default_mode = "normal";

        use_system_clipboard = "always";

        use_smartcase_find = true;

        use_regex_search = true;

        gdefault = true;

        toggle_relative_line_numbers = true;

        highlight_on_yank_duration = 100;
      };

      # ============================================================
      # KEYMAP
      # ============================================================

      base_keymap = "VSCode";

      # ============================================================
      # DIRENV / NIX
      # ============================================================

      load_direnv = "shell_hook";

      # ============================================================
      # THEME
      # ============================================================

      theme = {
        mode = "dark";
        dark = "One Dark";
        light = "One Light";
      };

      # ============================================================
      # FONTS
      # ============================================================

      ui_font_size = 16;

      buffer_font_family = "JetBrainsMono Nerd Font";
      buffer_font_size = 16;
    };
  };
}
