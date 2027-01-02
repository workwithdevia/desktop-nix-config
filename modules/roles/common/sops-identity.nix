{lib, ...}: {
  options.my.sopsIdentity = {
    descriptor = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "Public age-plugin-sshagent descriptor (no private key material).";
    };
    runtimeFile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "External AGE identity descriptor path; never read by Nix.";
    };
    fingerprint = lib.mkOption {
      type = lib.types.nonEmptyStr;
      description = "Fingerprint checked when Bitwarden is selected as the SOPS identity provider.";
    };
    mode = lib.mkOption {
      type = lib.types.enum ["bitwarden" "physical"];
      default = "bitwarden";
      description = "SOPS identity provider: Bitwarden age-plugin-sshagent or a physical SSH private key.";
    };
    sshPrivateKey = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Persistent physical SSH private key used by sops.age.sshKeyPaths; never read by Nix.";
    };
    enableBitwardenAgent = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Explicitly expose the Dux Bitwarden SSH agent to this Home Manager user.";
    };
  };
}
