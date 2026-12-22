{pkgs, ...}: {
  home.packages = with pkgs; [
    # Ensure freerdp and libvirt are available if WinApps requires them locally.
    freerdp
  ];

  xdg.configFile."winapps" = {
    source = ./config;
    recursive = true;
  };
}
