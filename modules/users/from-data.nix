# Turns a validated user.toml into Home Manager settings.
{
  usersRoot,
  user,
  features,
}: {lib, ...}: {
  options.my.user.featureSecrets = lib.mkOption {
    type = lib.types.attrsOf (lib.types.listOf lib.types.str);
    default = {};
    description = "User secrets granted by the features enabled on this host.";
  };

  config = {
    my.user.featureSecrets =
      lib.filterAttrs (name: _: features.${name} or false) user.featureSecrets;

    my.sopsIdentity = {
      descriptor =
        if user.sops.identity == null
        then null
        else usersRoot + "/${user.sops.identity}";
      runtimeFile = user.sops.identityFile;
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
  };
}
