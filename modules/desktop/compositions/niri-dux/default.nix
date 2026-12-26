# Desktop composition: only assembles components.
{
  nixos = [
    ../../niri/nixos.nix
    ../../dux/nixos.nix
    ../../dux/greeter.nix
    ../../dux/apps.nix
    ../../common/keyring.nix
    {services.displayManager.dux-greeter.compositor.name = "niri";}
  ];

  home = [
    ../../niri/home.nix
    ../../dux/home.nix
    ../../dux/dcal.nix
    ../../common/autostart.nix
    ../../common/wayland-utils.nix
    ./home.nix
  ];
}
