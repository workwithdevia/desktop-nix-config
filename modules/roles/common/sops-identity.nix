# Every user must say which SSH identity unlocks their Home Manager secrets.
{lib, ...}: {
  options.my.sopsIdentity = {
    descriptor = lib.mkOption {
      type = lib.types.path;
      description = "Public age-plugin-sshagent descriptor (no private key material).";
    };
    fingerprint = lib.mkOption {
      type = lib.types.nonEmptyStr;
      description = "Fingerprint of the SSH key expected in the agent.";
    };
  };
}
