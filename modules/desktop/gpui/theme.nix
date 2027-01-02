# Gives GPUI Shell, GTK, Qt and Ghostty the Dux Shell look.
# Colours follow my.desktop.dux (theme and lightMode), like Dux itself.
{
  config,
  lib,
  pkgs,
  ...
}: let
  dux = config.my.desktop.dux;
  light = dux.lightMode;
  name =
    if dux.theme == "pink"
    then "pink"
    else "purple";

  # Copied from the Dux stock themes.
  palettes = {
    pink = {
      dark = {
        accent = "#e91e63";
        onAccent = "#000000";
        secondary = "#f8bbd9";
        surface = "#191112";
        container = "#261d1e";
        high = "#312829";
        text = "#f0dee0";
        muted = "#d6c2c3";
        outline = "#9f8c8e";
      };
      light = {
        accent = "#c2185b";
        onAccent = "#ffffff";
        secondary = "#e91e63";
        surface = "#fff8f7";
        container = "#fbeaeb";
        high = "#f5e4e5";
        text = "#22191a";
        muted = "#524345";
        outline = "#847375";
      };
    };
    purple = {
      dark = {
        accent = "#d0bcff";
        onAccent = "#381e72";
        secondary = "#ccc2dc";
        surface = "#141218";
        container = "#211f24";
        high = "#2b292f";
        text = "#e6e0e9";
        muted = "#cac4cf";
        outline = "#948f99";
      };
      light = {
        accent = "#6750a4";
        onAccent = "#ffffff";
        secondary = "#625b71";
        surface = "#fef7ff";
        container = "#f2ecf4";
        high = "#ece6ee";
        text = "#1d1b20";
        muted = "#49454e";
        outline = "#7a757f";
      };
    };
  };
  c =
    palettes.${
      name
    }.${
      if light
      then "light"
      else "dark"
    };

  status =
    if light
    then {
      red = "#b3261e";
      orange = "#b45309";
      yellow = "#8a6d00";
      green = "#2e7d32";
      cyan = "#006876";
    }
    else {
      red = "#f2b8b5";
      orange = "#ffb86c";
      yellow = "#e5c07b";
      green = "#81c995";
      cyan = "#7fd5e0";
    };

  toml = pkgs.formats.toml {};

  gtkCss = ''
    @define-color accent_color ${c.accent};
    @define-color accent_bg_color ${c.accent};
    @define-color accent_fg_color ${c.onAccent};
    @define-color window_bg_color ${c.surface};
    @define-color window_fg_color ${c.text};
    @define-color view_bg_color ${c.surface};
    @define-color view_fg_color ${c.text};
    @define-color headerbar_bg_color ${c.surface};
    @define-color headerbar_fg_color ${c.text};
    @define-color sidebar_bg_color ${c.container};
    @define-color sidebar_fg_color ${c.text};
    @define-color card_bg_color ${c.container};
    @define-color card_fg_color ${c.text};
    @define-color popover_bg_color ${c.high};
    @define-color popover_fg_color ${c.text};
    @define-color dialog_bg_color ${c.high};
    @define-color dialog_fg_color ${c.text};
  '';
in {
  xdg.configFile = {
    # Replace GTK files that an app or a previous session may have written.
    "gtk-3.0/settings.ini".force = true;
    "gtk-3.0/gtk.css".force = true;
    "gtk-4.0/settings.ini".force = true;
    "gtk-4.0/gtk.css".force = true;

    # Dux-like island bar: floating pills with the clock in the centre.
    "gpuishell/config.toml" = {
      force = true;
      source = toml.generate "gpuishell-config.toml" {
        bar = {
          position = "top";
          style = "bubbles";
          size = 36.0;
          show_border = false;
          widget_background = false;
          widget_border = false;
          start = ["LauncherBtn" "Workspaces"];
          center = [["Clock" "Mpris"]];
          end = [
            (["Systray"]
              ++ lib.optional dux.battery "Battery"
              ++ ["KeyboardLayout" "Notifications" "Settings"])
          ];
        };
        notification.popup_position = "top-right";
        osd.position = "bottom";
      };
    };

    "gpuishell/theme.toml" = {
      force = true;
      source = toml.generate "gpuishell-theme.toml" {
        name = "Dux ${name}";
        font_size = 14.0;
        radius_scale = 1.33;
        opacity = 0.92;
        base16 = {
          base00 = c.surface;
          base01 = c.container;
          base02 = c.high;
          base03 = c.outline;
          base04 = c.muted;
          base05 = c.text;
          base06 = c.text;
          base07 = c.text;
          base08 = status.red;
          base09 = status.orange;
          base0a = status.yellow;
          base0b = status.green;
          base0c = status.cyan;
          base0d = c.accent;
          base0e = c.secondary;
          base0f = c.outline;
        };
      };
    };
  };

  gtk = {
    enable = true;
    gtk2.force = true;
    theme = {
      name =
        if light
        then "adw-gtk3"
        else "adw-gtk3-dark";
      package = pkgs.adw-gtk3;
    };
    iconTheme = {
      name =
        if light
        then "Papirus-Light"
        else "Papirus-Dark";
      package = pkgs.papirus-icon-theme;
    };
    font = {
      name = "Google Sans Flex";
      size = 11;
    };
    gtk3.extraCss = gtkCss;
    gtk4.extraCss = gtkCss;
  };

  dconf.settings."org/gnome/desktop/interface".color-scheme =
    if light
    then "prefer-light"
    else "prefer-dark";

  qt = {
    enable = true;
    platformTheme.name = "gtk3";
  };

  programs.ghostty = {
    settings = {
      theme = lib.mkForce "dux";
      window-theme = "ghostty";
    };
    themes.dux = {
      background = c.surface;
      foreground = c.text;
      cursor-color = c.accent;
      selection-background = c.high;
      selection-foreground = c.text;
      palette = [
        "0=${
          if light
          then c.text
          else c.high
        }"
        "1=${status.red}"
        "2=${status.green}"
        "3=${status.yellow}"
        "4=${c.accent}"
        "5=${c.secondary}"
        "6=${status.cyan}"
        "7=${c.muted}"
        "8=${c.outline}"
        "9=${status.red}"
        "10=${status.green}"
        "11=${status.orange}"
        "12=${c.accent}"
        "13=${c.secondary}"
        "14=${status.cyan}"
        "15=${c.text}"
      ];
    };
  };
}
