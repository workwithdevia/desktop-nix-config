# Every user must say which SSH identity unlocks their Home Manager secrets.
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
      description = "Identity file provisioned outside the flake; used instead of descriptor.";
    };
    fingerprint = lib.mkOption {
      type = lib.types.nonEmptyStr;
      description = "Fingerprint of the SSH key expected in the agent.";
    };
  };
}
