{
  config,
  lib,
  hostDir,
  hostMetadata,
  ...
}: let
  cfg = config.my.services.gitlabRunner;
  authFile = "/run/secrets-rendered/gitlab-runner-auth.env";
  systemSecretsFile = hostDir + "/system-secrets.yaml";
in {
  options.my.services.gitlabRunner = {
    enable = lib.mkEnableOption "unprivileged GitLab Runner for trusted builds";
    tokenSecret = lib.mkOption {
      type = lib.types.str;
      default = "gitlab/runner_token";
    };
    gitlabUrl = lib.mkOption {
      type = lib.types.str;
      default = "https://gitlab.com";
    };
    user = lib.mkOption {
      type = lib.types.str;
      default = "gitlab-runner";
    };
    group = lib.mkOption {
      type = lib.types.str;
      default = "gitlab-runner";
    };
    concurrency = lib.mkOption {
      type = lib.types.ints.between 1 2;
      default = 1;
    };
    requestConcurrency = lib.mkOption {
      type = lib.types.ints.between 1 2;
      default = 1;
    };
  };

  config = lib.mkMerge [
    {
      # Runner remains opt-in until this host's SOPS recipient and unique
      # GitLab runner authentication token have been provisioned.
      my.services.gitlabRunner = {
        enable = hostMetadata.features.gitlabRunner;
        gitlabUrl = hostMetadata.settings.gitlabRunner.url;
        inherit (hostMetadata.settings.gitlabRunner) concurrency requestConcurrency;
      };

      users.groups.${cfg.group} = {};
      users.users.${cfg.user} = {
        isSystemUser = true;
        inherit (cfg) group;
        extraGroups = [];
        home = "/var/lib/gitlab-runner";
        createHome = false;
      };
    }
    (lib.mkIf cfg.enable {
      assertions = [
        {
          assertion = builtins.pathExists systemSecretsFile;
          message = "Create hosts/<host>/system-secrets.yaml for NixOS secrets; do not reuse the Home Manager secrets.yaml.";
        }
      ];

      # Only declared host users and this untrusted service account may connect
      # to the Nix daemon. Never add the Runner to trusted-users.
      nix.settings.allowed-users = lib.mkAfter [cfg.user];

      sops.secrets.${cfg.tokenSecret} = {
        sopsFile = systemSecretsFile;
        owner = cfg.user;
        inherit (cfg) group;
        mode = "0400";
      };

      sops.templates."gitlab-runner-auth.env" = {
        path = authFile;
        owner = cfg.user;
        inherit (cfg) group;
        mode = "0400";
        content = ''
          CI_SERVER_URL=${cfg.gitlabUrl}
          CI_SERVER_TOKEN=${config.sops.placeholder.${cfg.tokenSecret}}
        '';
      };

      services.gitlab-runner = {
        enable = true;
        settings.concurrent = cfg.concurrency;
        services.main = {
          authenticationTokenConfigFile = authFile;
          executor = "shell";
          description = "${config.networking.hostName}-build-runner";
          limit = cfg.concurrency;
          inherit (cfg) requestConcurrency;
          debugTraceDisabled = true;
        };
      };

      systemd.services.gitlab-runner = {
        after = ["network-online.target"];
        wants = ["network-online.target"];
        serviceConfig = {
          DynamicUser = lib.mkForce false;
          User = cfg.user;
          Group = cfg.group;
          NoNewPrivileges = true;
          PrivateTmp = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          ProtectKernelTunables = true;
          ProtectKernelModules = true;
          ProtectControlGroups = true;
          RestrictSUIDSGID = true;
          LockPersonality = true;
          RestrictRealtime = true;
        };
      };
    })
  ];
}
