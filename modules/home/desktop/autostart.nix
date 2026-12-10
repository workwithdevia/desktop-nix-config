{lib, ...}: {
  # Declarative Bitwarden desktop autostart.
  xdg.configFile."autostart/bitwarden.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Bitwarden
    Comment=Bitwarden password manager
    Exec=${lib.getExe pkgs.bitwarden-desktop} %U
    TryExec=${lib.getExe pkgs.bitwarden-desktop}
    Icon=bitwarden
    Terminal=false
    Categories=Utility;
    MimeType=x-scheme-handler/bitwarden;
    StartupNotify=true
  '';
}
