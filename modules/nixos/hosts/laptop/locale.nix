# Laptop: teclado, idioma (es_CO) y documentación.
{pkgs, ...}: {
  services.xserver.xkb = {
    layout = "latam";
    variant = "";
  };

  i18n.defaultLocale = "es_CO.UTF-8";

  i18n.supportedLocales = [
    "es_CO.UTF-8/UTF-8"
    "es_ES.UTF-8/UTF-8"
    "en_US.UTF-8/UTF-8"
  ];

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "es_CO.UTF-8";
    LC_IDENTIFICATION = "es_CO.UTF-8";
    LC_MEASUREMENT = "es_CO.UTF-8";
    LC_MONETARY = "es_CO.UTF-8";
    LC_NAME = "es_CO.UTF-8";
    LC_NUMERIC = "es_CO.UTF-8";
    LC_PAPER = "es_CO.UTF-8";
    LC_TELEPHONE = "es_CO.UTF-8";
    LC_TIME = "es_CO.UTF-8";
  };

  environment.sessionVariables = {
    LANG = "es_CO.UTF-8";
    LC_ALL = "es_CO.UTF-8";
    LC_MESSAGES = "es_CO.UTF-8";
    LANGUAGE = "es_CO:es_ES:es";
  };

  documentation.man.enable = true;
  environment.systemPackages = with pkgs; [
    glibcLocales
    man-pages
  ];
}
