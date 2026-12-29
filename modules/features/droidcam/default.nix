{lib}: {
  description = "Use a phone as a webcam through DroidCam.";
  options.port = lib.mkOption {
    type = lib.types.port;
    default = 4747;
    description = "DroidCam port on the phone.";
  };
  nixos = [./nixos.nix];
}
