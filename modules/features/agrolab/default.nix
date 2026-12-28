{lib}: {
  description = "AgroLab working directories owned by the primary user.";
  options = {
    root = lib.mkOption {
      type = lib.types.strMatching "/.+";
      default = "/agrolab";
    };
    directories = lib.mkOption {
      type = lib.types.listOf lib.types.nonEmptyStr;
      default = ["workspaces" "cache" "tmp" "datasets" "experiments" "assets"];
    };
  };
  nixos = [./nixos.nix];
}
