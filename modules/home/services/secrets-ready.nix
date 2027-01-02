{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.my.secretsReady;
  physicalMode = config.my.sopsIdentity.mode == "physical";
  systemctl = "${pkgs.systemd}/bin/systemctl";
  readyMarker = "%t/sops-nix-user-secrets.ready";

  dependsOnSecrets = _: {
    Unit =
      {
        After = ["sops-nix.service"];
        Requires = ["sops-nix.service"];
      }
      // lib.optionalAttrs (!physicalMode) {
        ConditionPathExists = readyMarker;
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
          # activation in Bitwarden mode; common-home.nix starts it after
          # Bitwarden is ready. Physical mode can use the default target.
          Install.WantedBy = lib.mkForce (lib.optional physicalMode "default.target");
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
