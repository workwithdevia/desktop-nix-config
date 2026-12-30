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
  check = settings: _:
    lib.optional (builtins.match "https://[^[:space:]]+" settings.url == null)
    "settings.gitlabRunner.url must be an https URL without whitespace";
  nixos = [./nixos.nix];
}
