# Ghostty is the terminal emulator.
# Zellij remains responsible for tabs, panes, sessions and SSH.
# The old Ghostty configuration is intentionally retained as a rollback reference.
_: {
  programs.ghostty = {
    enable = true;
    settings = {
      theme = "Nord";
      font-family = "JetBrainsMono Nerd Font";
      font-size = 11.5;
      background-opacity = 0.85;
      window-padding-x = 0;
      window-padding-y = 0;
      window-padding-balance = true;
      mouse-hide-while-typing = true;
      mouse-shift-capture = "never";
      copy-on-select = "clipboard";
      right-click-action = "paste";
      confirm-close-surface = false;
      keybind = "ctrl+shift+comma=reload_config";
    };
  };
}
