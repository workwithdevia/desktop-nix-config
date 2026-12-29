{lib}: {
  description = "Example opt-in feature with independent NixOS and Home Manager layers.";

  options.dataDirectory = lib.mkOption {
    type = lib.types.strMatching "/[A-Za-z0-9._/-]+";
    default = "/var/lib/example-feature";
    description = "Absolute directory managed by the example feature.";
  };

  nixos = [./nixos.nix];
  home = [./home.nix];
}
