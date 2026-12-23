{
  my.persistence.directories = [".local/share/dankcal"];

  programs.dux-calendar = {
    enable = true;

    systemd = {
      enable = true;
      target = "graphical-session.target";
    };
  };
}
