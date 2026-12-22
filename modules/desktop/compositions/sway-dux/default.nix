# Composición de escritorio: solo ensambla componentes.
{
  nixos = [
    ../../sway/nixos.nix
    ../../sway/portal.nix
    ../../dux/nixos.nix
    ../../dux/greeter.nix
    ../../dux/apps.nix
    ../../common/keyring.nix
    {services.displayManager.dux-greeter.compositor.name = "sway";}
  ];

  home = [
    ../../sway/home.nix
    ../../dux/home.nix
    ../../dux/dcal.nix
    ../../common/autostart.nix
    ../../common/wayland-utils.nix
    ./home.nix
  ];
}
