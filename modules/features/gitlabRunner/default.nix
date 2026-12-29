{lib}: let
  slots = lib.mkOption {
    type = lib.types.ints.between 1 2;
    default = 1;
  };
in {
  description = "Unprivileged GitLab Runner.";
  options = {
    url = lib.mkOption {
      type = lib.types.strMatching "https://.+";
      default = "https://gitlab.com";
    };
    concurrency = slots;
    requestConcurrency = slots;
  };
  nixos = [./nixos.nix];
}
