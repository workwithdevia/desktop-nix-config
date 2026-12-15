{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.my.secretsReady;
  systemctl = "${pkgs.systemd}/bin/systemctl";
  readyMarker = "%t/sops-nix-user-secrets.ready";

  dependsOnSecrets = _: {
    Unit = {
      ConditionPathExists = readyMarker;
      After = ["sops-nix.service"];
      Requires = ["sops-nix.service"];
    };
  };
in {
  options.my.secretsReady = {
    enable = lib.mkEnableOption "gate user services on Bitwarden-backed SOPS secrets" // {default = true;};

    services = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = ["litellm"];
      description = "systemd --user services that require successfully decrypted Home Manager secrets.";
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.user.services =
      {
        sops-nix = {
          # Do not start this unit from default.target or during Home Manager
          # activation. common-home.nix starts it after Bitwarden is ready.
          Install.WantedBy = lib.mkForce [];
          Service =
            {
              Restart = lib.mkForce "no";
            }
            // lib.optionalAttrs (cfg.services != []) {
              ExecStartPost = lib.mkAfter [
                "-${systemctl} --user start --no-block ${lib.concatMapStringsSep " " (service: "${service}.service") cfg.services}"
              ];
            };
        };
      }
      // lib.genAttrs cfg.services dependsOnSecrets;
  };
}
