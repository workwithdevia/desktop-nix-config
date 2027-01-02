# Turns shared user data and host-specific user settings into Home Manager options.
{
  user,
  hostUser,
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
      descriptor = hostUser.sops.descriptorPath;
      runtimeFile = null;
      inherit (hostUser.sops) mode fingerprint sshPrivateKey enableBitwardenAgent;
    };

    sops.secrets = lib.genAttrs user.secrets (_: {mode = "0400";});

    programs.git.settings.user = lib.mkIf (user.git != null) {
      inherit (user.git) name email;
    };

    my.desktop.dux = {
      theme = lib.mkIf (user.desktop.dux.theme != null) user.desktop.dux.theme;
      lightMode = lib.mkIf user.desktop.dux.lightMode true;
      plugins = hostUser.desktop.dux.plugins;
    };
  };
}
