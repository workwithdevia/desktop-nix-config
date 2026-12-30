_: {
  xdg.configFile."sway/config.d/gpui-shell".text = ''
    # GPUi Shell is single-instance: invoking it again opens its launcher.
    bindsym $mod+d exec gpuishell
  '';
}
