# Declarative passwords for the accounts of each host.
#
# The hash lives in hosts/<host>/system-secrets.yaml (SOPS), under
# users/<user>/password-hash, encrypted for your editing key and for the
# host SSH key. sops-nix decrypts it (neededForUsers) before NixOS
# creates the accounts.
{
  config,
  lib,
  hostname,
  hostMetadata,
  ...
}: let
  secretsFile = ../../../hosts + "/${hostname}/system-secrets.yaml";
  recipient = hostMetadata.hostAgeRecipient or null;
  provisioned =
    recipient
    != null
    && builtins.pathExists secretsFile
    && lib.hasInfix "recipient: ${recipient}" (builtins.readFile secretsFile);

  secretName = name: "users/${name}/password-hash";
  normalUsers = lib.filterAttrs (_: user: user.isNormalUser) config.users.users;
  names = predicate: lib.concatStringsSep ", " (builtins.attrNames (lib.filterAttrs predicate normalUsers));

  withoutPassword = names (_: user: user.hashedPasswordFile == null);
  # These options have a different priority or leave the password in the store.
  otherSources = names (_: user:
    user.password
    != null
    || user.hashedPassword != null
    || user.initialPassword != null
    || user.initialHashedPassword != null);
  principal = hostMetadata.primaryUser;
in {
  config = lib.mkMerge [
    {
      # The declared password is applied on every activation, not only on creation.
      users.mutableUsers = false;

      assertions = [
        {
          assertion = provisioned;
          message = "Passwords are missing for '${hostname}'. Run: scripts/secrets/set-user-password.sh --host ${hostname} --user ${principal} --host-pubkey <ssh_host_ed25519_key.pub> (and 'git add' the files).";
        }
        {
          assertion = withoutPassword == "";
          message = "Normal accounts without hashedPasswordFile: ${withoutPassword}. Add them to 'users' in hosts/${hostname}/meta.nix.";
        }
        {
          assertion = otherSources == "";
          message = "Use only hashedPasswordFile (SOPS) in: ${otherSources}.";
        }
        {
          assertion = builtins.elem "wheel" config.users.users.${principal}.extraGroups;
          message = "Primary user '${principal}' must belong to wheel: root is locked.";
        }
      ];
    }
    (lib.mkIf provisioned {
      sops.secrets = lib.listToAttrs (map (name:
          lib.nameValuePair (secretName name) {
            sopsFile = secretsFile;
            neededForUsers = true;
          })
        hostMetadata.users);

      users.users = lib.genAttrs hostMetadata.users (name: {
        hashedPasswordFile = config.sops.secrets.${secretName name}.path;
      });
    })
  ];
}
