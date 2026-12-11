# Generado por configure-secrets-wait.sh (corregido por fix-secrets-wait.sh)
# Orden (systemd --user):
#   bitwarden-ssh-agent-ready -> sops-nix -> my.secretsReady.services
# - La espera nunca falla ni bloquea el switch más de timeoutSec.
# - sops-nix reintenta hasta que el agente tenga la llave y, al terminar bien,
#   arranca los servicios dependientes.
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.my.secretsReady;
  systemctl = "${pkgs.systemd}/bin/systemctl";

  waitScript = pkgs.writeShellScript "wait-bitwarden-ssh-agent" ''
    set -u
    sock="''${BW_SOCK:?BW_SOCK no definido}"
    match=${lib.escapeShellArg cfg.keyMatch}
    end=$(( $(${pkgs.coreutils}/bin/date +%s) + ${toString cfg.timeoutSec} ))
    echo "Esperando el agente SSH de Bitwarden en $sock ..."
    while :; do
      if [ -S "$sock" ]; then
        if keys=$(SSH_AUTH_SOCK="$sock" ${pkgs.openssh}/bin/ssh-add -l 2>/dev/null); then
          if [ -z "$match" ] || printf '%s\n' "$keys" | ${pkgs.gnugrep}/bin/grep -qF -- "$match"; then
            echo "Agente SSH de Bitwarden listo"
            exit 0
          fi
        fi
      fi
      if [ "$(${pkgs.coreutils}/bin/date +%s)" -ge "$end" ]; then
        echo "Aviso: el agente no está listo tras ${toString cfg.timeoutSec}s; sops-nix reintentará" >&2
        exit 0
      fi
      ${pkgs.coreutils}/bin/sleep ${toString cfg.pollSec}
    done
  '';

  dependsOnSecrets = _: {
    Unit = {
      After = ["sops-nix.service"];
      Requires = ["sops-nix.service"];
    };
  };
in {
  options.my.secretsReady = {
    enable = lib.mkEnableOption "esperar a Bitwarden SSH agent y sops-nix antes de los servicios con secrets" // {default = true;};
    sshAuthSock = lib.mkOption {
      type = lib.types.str;
      default = config.sops.environment.SSH_AUTH_SOCK or "%t/qs-bitwarden-cli/ssh-agent.sock";
      description = "Socket del agente SSH (se admiten especificadores systemd como %t).";
    };
    keyMatch = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Texto que debe aparecer en `ssh-add -l` (vacío = cualquier llave).";
    };
    timeoutSec = lib.mkOption {
      type = lib.types.int;
      default = 60;
    };
    pollSec = lib.mkOption {
      type = lib.types.int;
      default = 3;
    };
    retrySec = lib.mkOption {
      type = lib.types.int;
      default = 20;
      description = "Segundos entre reintentos de sops-nix si falla el descifrado.";
    };
    services = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = ["litellm"];
      description = "Servicios systemd --user que requieren sops-nix.service.";
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.user.services =
      {
        bitwarden-ssh-agent-ready = {
          Unit.Description = "Espera a que el agente SSH de Bitwarden tenga la llave cargada";
          Service = {
            Type = "oneshot";
            RemainAfterExit = true;
            Environment = ["BW_SOCK=${cfg.sshAuthSock}"];
            ExecStart = "${waitScript}";
            TimeoutStartSec = cfg.timeoutSec + 30;
          };
          Install.WantedBy = ["default.target"];
        };

        sops-nix = {
          Unit = {
            After = ["bitwarden-ssh-agent-ready.service"];
            Wants = ["bitwarden-ssh-agent-ready.service"];
            StartLimitIntervalSec = 0;
          };
          Service =
            {
              Restart = lib.mkDefault "on-failure";
              RestartSec = lib.mkDefault cfg.retrySec;
            }
            // lib.optionalAttrs (cfg.services != []) {
              ExecStartPost = [
                "-${systemctl} --user start --no-block ${lib.concatMapStringsSep " " (s: "${s}.service") cfg.services}"
              ];
            };
        };
      }
      // lib.genAttrs cfg.services dependsOnSecrets;
  };
}
