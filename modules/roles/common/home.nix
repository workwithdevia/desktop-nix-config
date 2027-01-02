# Common role — Home Manager shared across all hosts
{
  config,
  pkgs,
  lib,
  inputs,
  ...
}: let
  agePluginSshagent = pkgs.callPackage ../../secrets/age-plugin-sshagent.nix {};
  physicalMode = config.my.sopsIdentity.mode == "physical";
  physicalSshKey = config.my.sopsIdentity.sshPrivateKey;
  bitwardenAgentEnabled = config.my.sopsIdentity.enableBitwardenAgent;

  ageIdentityFile =
    if config.my.sopsIdentity.runtimeFile != null
    then config.my.sopsIdentity.runtimeFile
    else "${config.home.homeDirectory}/.config/sops/age/nix.age-plugin-sshagent.identity";

  bitwardenSshSocket = "%t/${config.my.desktop.sshAgentSocket}";
  sopsInstallSecrets = import ../../secrets/sops-install-secrets-patched.nix {
    inherit inputs pkgs;
  };
in {
  # Keep validation inside the module graph. A top-level Nix `assert` here
  # evaluates `config` before the module system has finished importing modules,
  # causing infinite recursion while resolving Home Manager's module arguments.
  assertions = [
    {
      assertion = !physicalMode || (physicalSshKey != null && lib.hasPrefix "${config.home.homeDirectory}/.ssh/" physicalSshKey);
      message = "Physical SOPS mode requires sshPrivateKey under the user's ~/.ssh directory.";
    }
    {
      assertion = physicalMode || bitwardenAgentEnabled;
      message = "Bitwarden SOPS mode requires enableBitwardenAgent=true.";
    }
  ];

  imports = [
    ../../home
    ../../home/packages
    ./sops-identity.nix
    ../../desktop/common/ssh-agent.nix
  ];

  home.packages =
    [pkgs.sops pkgs.ssh-to-age]
    ++ lib.optionals (!physicalMode) [agePluginSshagent];

  # Interactive SOPS uses the selected identity too. Physical mode derives
  # the AGE identity on demand; the private key itself never enters the Nix store.
  home.sessionVariables =
    lib.optionalAttrs physicalMode {
      SOPS_AGE_KEY_CMD = "${pkgs.ssh-to-age}/bin/ssh-to-age -private-key -i ${lib.escapeShellArg physicalSshKey}";
    }
    // lib.optionalAttrs (!physicalMode) {
      SOPS_AGE_KEY_FILE = ageIdentityFile;
    };

  home.file.".config/sops/age/nix.age-plugin-sshagent.identity" = lib.mkIf (!physicalMode && config.my.sopsIdentity.descriptor != null) {
    source = config.my.sopsIdentity.descriptor;
  };

  # Keep the current Bitwarden recipient unchanged on other hosts. On a
  # physical-key host sops-nix converts the installed OpenSSH key with
  # ssh-to-age; the secrets file must contain that corresponding recipient.
  sops.age = {
    generateKey = false;
    plugins = lib.optionals (!physicalMode) [agePluginSshagent];
    keyFile =
      if physicalMode
      then null
      else ageIdentityFile;
    sshKeyPaths = lib.mkForce (lib.optionals physicalMode [physicalSshKey]);
  };

  sops.package = sopsInstallSecrets;
  # The user SOPS service is enabled by default.target. Make its runtime key
  # mount an explicit prerequisite, independently of Home Manager activation.
  systemd.user.services.sops-nix.Unit.RequiresMountsFor = lib.mkIf physicalMode physicalSshKey;

  # sops-nix invokes ssh-to-age for age.sshKeyPaths. Its default PATH only
  # contains age plugins, so include ssh-to-age explicitly for physical mode.
  sops.environment =
    {
      PATH = lib.mkForce (lib.makeBinPath (
        [pkgs.ssh-to-age]
        ++ lib.optionals (!physicalMode) [agePluginSshagent]
      ));
    }
    // lib.optionalAttrs (!physicalMode) {
      SSH_AUTH_SOCK = bitwardenSshSocket;
    };

  # Interactive SOPS uses the physical key; it remains outside the Nix store.
  home.shellAliases = lib.optionalAttrs physicalMode {
    sops-physical = ''env -u SOPS_AGE_KEY_FILE -u SOPS_AGE_KEY -u SOPS_AGE_SSH_PRIVATE_KEY_FILE -u SOPS_AGE_SSH_PRIVATE_KEY_CMD sops'';
  };

  # The Bitwarden watcher exists only when Bitwarden is the selected SOPS provider.
  systemd.user.services.bitwarden-sops-trigger = lib.mkIf (!physicalMode) {
    Unit = {
      Description = "Start sops-nix once the Bitwarden SSH agent is unlocked";
      After = ["graphical-session.target"];
      PartOf = ["graphical-session.target"];
    };
    Service = {
      Type = "simple";
      RemainAfterExit = true;
      Restart = "on-failure";
      RestartSec = "10s";
      ExecStart = "${pkgs.writeShellScript "bitwarden-sops-trigger" ''
        set -euo pipefail
        : "''${XDG_RUNTIME_DIR:?XDG_RUNTIME_DIR is not set}"
        export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/${config.my.desktop.sshAgentSocket}"
        identity_file="${ageIdentityFile}"
        ready_marker="$XDG_RUNTIME_DIR/sops-nix-user-secrets.ready"
        rm -f "$ready_marker"
        expected_fingerprint="${config.my.sopsIdentity.fingerprint}"
        echo "Waiting for Bitwarden SSH agent and SOPS identity..."
        until [ -s "$identity_file" ] \
          && [ -S "$SSH_AUTH_SOCK" ] \
          && ${pkgs.openssh}/bin/ssh-add -l 2>/dev/null \
            | ${pkgs.gnugrep}/bin/grep --quiet --fixed-strings "$expected_fingerprint"; do
          sleep 2
        done
        touch "$ready_marker"
        if ! ${pkgs.systemd}/bin/systemctl --user start sops-nix.service; then
          rm -f "$ready_marker"
          exit 1
        fi
      ''}";
    };
    Install.WantedBy = ["graphical-session.target"];
  };
}
