# Profile: secrets — Manage encrypted secrets with sops-nix (AGE encryption)
# Secrets are defined in hosts/<hostname>/secrets.yaml and decrypted automatically.
# when running nixos-rebuild. They are exposed as files at fixed paths.
{
  config,
  inputs,
  pkgs,
  lib,
  ...
}: {
  imports = [inputs.sops-nix.nixosModules.sops];

  # The Home Manager-level sops-nix service runs as `workwithdevia`,
  # which cannot read the root:root 0600 host key. Make it readable by the
  # group `users` (the user's primary group is already active; no re-login required).
  # The activation script fixes permissions on each `nixos-rebuild`
  # immediately; tmpfiles reapplies them at every boot.
  system.activationScripts.hostKeyReadable = {
    deps = ["users"];
    text = ''
      chgrp users /etc/ssh/ssh_host_ed25519_key
      chmod 0640 /etc/ssh/ssh_host_ed25519_key
    '';
  };

  systemd.tmpfiles.rules = [
    "z /etc/ssh/ssh_host_ed25519_key 0640 root users"
  ];

  sops = {
    gnupg.sshKeyPaths = [];
    defaultSopsFile = ../../../hosts/${config.networking.hostName}/secrets.yaml;
    age = {
      generateKey = true;
      keyFile = "/var/lib/sops/age-key";
      sshKeyPaths = ["/etc/ssh/ssh_host_ed25519_key"];
    };
    secrets = {
      # rclone → configuration file read by the rclone-google-drive service
      "rclone/config" = {
        path = "/home/workwithdevia/.config/rclone/rclone.conf";
        owner = "workwithdevia";
        group = "users";
        mode = "0600";
      };
      # GitLab Runner → registration token for local CI/CD
      "gitlab/runner_token" = {
        owner = "gitlab-runner";
        group = "gitlab-runner";
        mode = "0400";
      };
    };
  };
}
