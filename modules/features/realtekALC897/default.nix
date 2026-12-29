{lib}: {
  description = "4.0 surround for the Realtek ALC897 codec.";
  options = {
    defaultMode = lib.mkOption {
      type = lib.types.enum ["music" "cine" "usb-jack"];
      default = "music";
      description = "Audio mode applied at login.";
    };
    limiter = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "LADSPA limiter on the surround outputs.";
    };
  };
  nixos = [./nixos.nix];
}
