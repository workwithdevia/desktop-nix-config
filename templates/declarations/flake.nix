{
  description = "Host and user declarations for desktop-nix-config";

  inputs.desktop-nix-config.url = "github:workwithdevia/desktop-nix-config";

  outputs = inputs: inputs.desktop-nix-config.lib.mkOutputs ./.;
}
