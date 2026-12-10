{pkgs, ...}: {
  fonts.fontconfig.enable = true;

  home.packages = with pkgs; [
    # Existing programming and icon fonts
    fira-code
    font-awesome
    nerd-fonts.jetbrains-mono
    nerd-fonts.symbols-only

    # Office standards (metric-compatible replacements for LibreOffice)
    liberation_ttf # Metric-compatible replacements for Arial, Times New Roman, and Courier New
    dejavu_fonts # Broad coverage of classic Linux characters and symbols

    # Broad Unicode and emoji coverage
    noto-fonts # Google's universal fonts to prevent missing glyphs
    noto-fonts-cjk-sans # Asian character support (Chinese, Japanese, Korean)
    noto-fonts-color-emoji # System-wide color emoji
    google-fonts

    # Popular web and desktop UI typefaces
    inter # Standard typeface for modern interfaces
    roboto # Android / Material Design typeface
    cantarell-fonts # Default GNOME desktop typeface

    # Official proprietary Microsoft fonts
    corefonts # Arial, Times New Roman, Georgia, Verdana, Trebuchet MS, etc.
  ];
}
