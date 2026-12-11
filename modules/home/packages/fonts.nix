{pkgs, ...}: {
  fonts.fontconfig = {
    enable = true;

    # Fallback para los iconos Nerd Font utilizados por DankMaterialShell
    configFile."99-google-sans-flex-nerd-fallback.conf" = {
      target = "99-google-sans-flex-nerd-fallback.conf";

      text = ''
        <?xml version="1.0"?>
        <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
        <fontconfig>
          <alias binding="same">
            <family>Google Sans Flex</family>
            <accept>
              <family>Symbols Nerd Font</family>
            </accept>
          </alias>
        </fontconfig>
      '';
    };
  };

  home.packages = with pkgs; [
    # Programming and icon fonts
    fira-code
    font-awesome
    nerd-fonts.jetbrains-mono
    nerd-fonts.symbols-only

    # Office standards
    liberation_ttf
    dejavu_fonts

    # Broad Unicode and emoji coverage
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
    google-fonts

    # Desktop UI typefaces
    inter
    roboto
    cantarell-fonts

    # Microsoft fonts
    corefonts
  ];
}
