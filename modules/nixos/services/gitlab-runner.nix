# Service: GitLab Runner — local CI/CD
# Shell executor using systemd directly.
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.gitlab-runner-local;
in {
  options.services.gitlab-runner-local = {
    enable = lib.mkEnableOption "GitLab Runner local CI/CD (shell executor)";

    gitlabUrl = lib.mkOption {
      type = lib.types.str;
      default = "https://gitlab.com";
    };

    tokenFile = lib.mkOption {
      type = lib.types.str;
      default = "/run/user/1000/secrets/gitlab/runner_token";
      description = "Path to the registration token decrypted by Home Manager sops-nix (Bitwarden). Only needed on first registration.";
    };

    tags = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        config.networking.hostName
        "nixos"
        "x86_64-linux"
      ];
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [
      pkgs.gitlab-runner
    ];

    users.groups.gitlab-runner = {};

    users.users.gitlab-runner = {
      isSystemUser = true;
      group = "gitlab-runner";
      extraGroups = ["wheel"];
    };

    systemd.services.gitlab-runner-register = {
      description = "Register GitLab Runner (oneshot)";
      restartIfChanged = false;
      after = ["network-online.target"];
      wants = ["network-online.target"];
      wantedBy = ["multi-user.target"];

      path = with pkgs; [
        bash
        coreutils
        git
        nix
        gnused
        gitlab-runner
      ];

      serviceConfig = {
        Type = "oneshot";
        User = "root";
        Group = "root";
        Environment = "HOME=/var/lib/gitlab-runner";
        StateDirectory = "gitlab-runner";
        RemainAfterExit = true;

        ExecStart = pkgs.writeShellScript "gitlab-runner-register-once" ''
          set -euo pipefail

          CONFIG="/etc/gitlab-runner/config.toml"
          TOKEN_FILE="${cfg.tokenFile}"

          echo "Checking GitLab Runner registration..."

          if [ -f "$CONFIG" ] && grep -qE '^[[:space:]]*token[[:space:]]*=' "$CONFIG"; then
            echo "GitLab Runner already registered."
          else
            if [ ! -r "$TOKEN_FILE" ]; then
              echo "Token file $TOKEN_FILE is not readable yet." >&2
              echo "Unlock Bitwarden so Home Manager sops-nix decrypts it, then run: sudo systemctl start gitlab-runner-register" >&2
              exit 1
            fi

            echo "Registering runner on ${cfg.gitlabUrl}..."
            TOKEN="$(cat "$TOKEN_FILE")"

            ${pkgs.gitlab-runner}/bin/gitlab-runner register \
              --non-interactive \
              --url "${cfg.gitlabUrl}" \
              --registration-token "$TOKEN" \
              --executor shell \
              --shell bash \
              --tag-list "${lib.concatStringsSep "," cfg.tags}" \
              --description "${config.networking.hostName}-nixos-runner"

            echo "Runner registered successfully."
          fi

          echo "Configuring GitLab Runner..."

          ${pkgs.gnused}/bin/sed -i \
            -E 's/^concurrent[[:space:]]*=.*/concurrent = 1/' \
            "$CONFIG"

          if ! grep -qE '^concurrent[[:space:]]*=' "$CONFIG"; then
            sed -i '1i concurrent = 1' "$CONFIG"
          fi

          if grep -qE '^check_interval[[:space:]]*=' "$CONFIG"; then
            sed -i \
              -E 's/^check_interval[[:space:]]*=.*/check_interval = 0/' \
              "$CONFIG"
          else
            sed -i '2i check_interval = 0' "$CONFIG"
          fi

          if grep -qE '^[[:space:]]*request_concurrency[[:space:]]*=' "$CONFIG"; then
            sed -i \
              -E 's/^[[:space:]]*request_concurrency[[:space:]]*=.*/request_concurrency = 2/' \
              "$CONFIG"
          else
            ${pkgs.gnused}/bin/sed -i \
              '/^\[\[runners\]\]/a request_concurrency = 2' \
              "$CONFIG"
          fi

          echo "GitLab Runner configuration:"
          echo "----------------------------------------"
          grep -E \
            '^(concurrent|check_interval|request_concurrency)[[:space:]]*=' \
            "$CONFIG" || true
          echo "----------------------------------------"
        '';
      };
    };

    systemd.services.gitlab-runner = {
      description = "GitLab Runner (system-mode shell executor)";
      restartIfChanged = false;
      after = [
        "gitlab-runner-register.service"
        "network-online.target"
      ];
      wants = ["network-online.target"];
      requires = ["gitlab-runner-register.service"];
      wantedBy = ["multi-user.target"];

      path = with pkgs; [
        bash
        git
        nix
        coreutils
        gitMinimal
        config.system.build.nixos-rebuild
      ];

      serviceConfig = {
        Type = "simple";
        User = "root";
        Group = "root";
        Environment = "HOME=/var/lib/gitlab-runner";
        WorkingDirectory = "/var/lib/gitlab-runner";
        StateDirectory = "gitlab-runner";
        ExecStart =
          "${pkgs.gitlab-runner}/bin/gitlab-runner run"
          + " --config /etc/gitlab-runner/config.toml"
          + " --working-directory /var/lib/gitlab-runner";
        Restart = "always";
        RestartSec = 10;
        TimeoutStopSec = "30s";
      };
    };

    security.sudo.extraRules = [
      {
        users = ["gitlab-runner"];
        commands = [
          {
            command = "/run/current-system/sw/bin/nix";
            options = ["NOPASSWD" "SETENV"];
          }
          {
            command = "${pkgs.nix}/bin/nix";
            options = ["NOPASSWD" "SETENV"];
          }
          {
            command = "/run/current-system/sw/bin/nixos-rebuild";
            options = ["NOPASSWD" "SETENV"];
          }
          {
            command = "${config.system.build.nixos-rebuild}/bin/nixos-rebuild";
            options = ["NOPASSWD" "SETENV"];
          }
        ];
      }
    ];
  };
}
