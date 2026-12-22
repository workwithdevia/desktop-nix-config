# Contraseñas declarativas de las cuentas de cada host.
#
# El hash vive en hosts/<host>/system-secrets.yaml (SOPS), bajo
# users/<usuario>/password-hash, cifrado para tu clave de edición y para la
# clave SSH del host. sops-nix lo descifra (neededForUsers) antes de que
# NixOS cree las cuentas.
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
  # Estas opciones tienen prioridad distinta o dejan la contraseña en el store.
  otherSources = names (_: user:
    user.password
    != null
    || user.hashedPassword != null
    || user.initialPassword != null
    || user.initialHashedPassword != null);
  principal = builtins.head hostMetadata.users;
in {
  config = lib.mkMerge [
    {
      # La contraseña declarada se aplica en cada activación, no solo al crear.
      users.mutableUsers = false;

      assertions = [
        {
          assertion = provisioned;
          message = "Faltan las contraseñas de '${hostname}'. Ejecuta: scripts/secrets/set-user-password.sh --host ${hostname} --user ${principal} --host-pubkey <ssh_host_ed25519_key.pub> (y haz 'git add' de los archivos).";
        }
        {
          assertion = withoutPassword == "";
          message = "Cuentas normales sin hashedPasswordFile: ${withoutPassword}. Añádelas a 'users' en hosts/${hostname}/meta.nix.";
        }
        {
          assertion = otherSources == "";
          message = "Usa solo hashedPasswordFile (SOPS) en: ${otherSources}.";
        }
        {
          assertion = builtins.elem "wheel" config.users.users.${principal}.extraGroups;
          message = "El usuario principal '${principal}' debe pertenecer a wheel: root está bloqueado.";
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
