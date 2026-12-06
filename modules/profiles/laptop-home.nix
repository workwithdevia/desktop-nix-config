# Profile: laptop-home — Home Manager extras for pc-portatil.
{
  imports = [../home/desktop/dux-shell/laptop-overrides.nix];

  # HP Elantech Touchpad.
  # Sway usa el archivo estático modules/home/desktop/sway/config (programs.sway de
  # NixOS); el módulo wayland.windowManager.sway de Home Manager NO está activo, así
  # que sus opciones se ignoran. Este fragmento se incluye con `include config.d/*`
  # al final del config, por lo que sobrescribe el bloque `input type:touchpad` base.
  xdg.configFile."sway/config.d/host-input".text = ''
    input type:touchpad {
      tap enabled
      tap_button_map lrm
      click_method clickfinger
      clickfinger_button_map lrm
      scroll_method two_finger
      natural_scroll disabled
      dwt enabled
      drag enabled
    }
  '';
}
