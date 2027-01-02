# Negative tests: invalid declarations must be rejected.
{
  pkgs,
  lib,
  validate,
  validateUser,
  validateHostUser,
  declarations,
  hostMetadata,
}: let
  readToml = path: builtins.fromTOML (builtins.readFile (declarations + path));

  name = builtins.head (builtins.attrNames hostMetadata);
  raw = readToml "/hosts/${name}/host.toml";
  features = raw.features or {};

  userName = builtins.head hostMetadata.${name}.users;
  user = readToml "/users/${userName}/user.toml";
  hostUser = raw.userSettings.${userName};

  hostCases = {
    "unknown key" = raw // {bogusKey = true;};
    "unknown feature" = raw // {features.bogusFeature = true;};
    "missing host user settings" = removeAttrs raw ["userSettings"];
    "host user settings for an undeclared account" =
      raw // {userSettings.stranger = hostUser;};
    "no role" = raw // {roles = [];};
    "two form factors" = raw // {roles = ["desktop" "laptop"];};
    "invalid desktop visual profile" =
      raw
      // {
        desktop = raw.desktop // {visualProfile = "balanced";};
      };
    "default profile not built" =
      raw
      // {
        profiles = {
          build = ["Design"];
          default = "Development";
        };
      };
    "settings for a disabled feature" =
      raw
      // {
        features = features // {waydroid = false;};
        settings.waydroid.externalInterface = "eth0";
      };
    "invalid setting value" =
      raw
      // {
        features = features // {waydroid = true;};
        settings.waydroid.externalInterface = 1;
      };
  };

  userCases = {
    "unknown user key" = user // {bogusKey = true;};
    "system uid" = user // {uid = 1;};
    "unknown feature secret" = user // {featureSecrets.bogus = [];};
  };

  physicalHostUser =
    hostUser
    // {
      sops =
        hostUser.sops
        // {
          mode = "physical";
          identityDescriptor = null;
          sshPrivateKey = "/home/${userName}/.ssh/sops_ed25519";
          enableBitwardenAgent = false;
        };
      desktop.dux.plugins = lib.filter (plugin: plugin != "bitwarden") hostUser.desktop.dux.plugins;
    };
  bitwardenHostUser =
    hostUser
    // {
      sops =
        hostUser.sops
        // {
          mode = "bitwarden";
          identityDescriptor = "administration/bitwarden.age-plugin-sshagent.identity";
          sshPrivateKey = null;
          enableBitwardenAgent = true;
        };
      desktop.dux.plugins = lib.unique (hostUser.desktop.dux.plugins ++ ["bitwarden"]);
    };
  identityCases = {
    "unknown host-user key" = hostUser // {unknownSetting = true;};
    "unknown Dux plugin" = hostUser // {desktop.dux.plugins = ["unavailable"];};
    "duplicate Dux plugin" =
      hostUser
      // {
        desktop.dux.plugins = hostUser.desktop.dux.plugins ++ [builtins.head hostUser.desktop.dux.plugins];
      };
    "physical identity without a key" =
      physicalHostUser
      // {
        sops = physicalHostUser.sops // {sshPrivateKey = null;};
      };
    "physical key outside the user's SSH directory" =
      physicalHostUser
      // {
        sops = physicalHostUser.sops // {sshPrivateKey = "/home/other/.ssh/sops_ed25519";};
      };
    "identity descriptor outside identities/" =
      bitwardenHostUser
      // {
        sops = bitwardenHostUser.sops // {identityDescriptor = "../outside.identity";};
      };
    "Bitwarden plugin without agent access" =
      physicalHostUser
      // {
        desktop =
          physicalHostUser.desktop
          // {
            dux.plugins = hostUser.desktop.dux.plugins ++ ["bitwarden"];
          };
      };
    "Bitwarden agent without plugin" =
      physicalHostUser
      // {
        sops = physicalHostUser.sops // {enableBitwardenAgent = true;};
        desktop =
          physicalHostUser.desktop
          // {
            dux.plugins = lib.filter (plugin: plugin != "bitwarden") hostUser.desktop.dux.plugins;
          };
      };
  };

  isPrivateMaterial = import ../private-material.nix {inherit lib;};

  accepted = check: cases:
    builtins.attrNames (lib.filterAttrs (
        _: value: (builtins.tryEval (builtins.deepSeq (check value) true)).success
      )
      cases);

  failures =
    accepted (validate name) hostCases
    ++ accepted (validateUser userName) userCases
    ++ accepted (validateHostUser name userName) identityCases;
in
  assert isPrivateMaterial ("x\n" + "AGE-SECRET-" + "KEY-1EXAMPLE");
  assert !(isPrivateMaterial "AGE-PLUGIN-SSHAGENT-1EXAMPLE");
    if failures != []
    then throw "schema accepted invalid input: ${lib.concatStringsSep ", " failures}"
    else
      pkgs.runCommand "schema-validation" {} ''
        touch "$out"
      ''
