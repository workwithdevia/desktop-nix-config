{
  description = "Host and user declarations for desktop-nix-config";

  inputs.core.url = "github:workwithdevia/desktop-nix-config";

  outputs = {core, ...}: core.lib.mkOutputs ./.;
}
