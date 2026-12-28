# Turns a validated user.toml into Home Manager settings.
{
  usersRoot,
  user,
}: {lib, ...}: {
  my.sopsIdentity = {
    descriptor = usersRoot + "/${user.sops.identity}";
    inherit (user.sops) fingerprint;
  };

  sops.secrets = lib.genAttrs user.secrets (_: {mode = "0400";});

  programs.git.settings.user = lib.mkIf (user.git != null) {
    inherit (user.git) name email;
  };

  my.desktop.dux = {
    theme = lib.mkIf (user.desktop.dux.theme != null) user.desktop.dux.theme;
    lightMode = lib.mkIf user.desktop.dux.lightMode true;
  };
}
