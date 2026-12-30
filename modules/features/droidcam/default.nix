{lib}: {
  description = "Use a phone as a webcam through DroidCam.";
  options.port = lib.mkOption {
    type = lib.types.port;
    default = 4747;
    description = "DroidCam port on the phone.";
  };
  check = _: meta: let
    address = meta.network.droidcamAddress;
  in
    if address == null
    then ["needs network.droidcamAddress"]
    else
      lib.optional (builtins.match "[A-Za-z0-9.:-]+" address == null)
      "needs network.droidcamAddress to be a plain host name or IP address";
  nixos = [./nixos.nix];
}
