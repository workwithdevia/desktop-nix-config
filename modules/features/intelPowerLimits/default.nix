{lib}: let
  watts = default:
    lib.mkOption {
      type = lib.types.ints.positive;
      inherit default;
    };
in {
  description = "Intel RAPL power limits and HWP energy preference.";
  options = {
    longTermWatts = watts 55;
    shortTermWatts = watts 70;
    energyPreference = lib.mkOption {
      type = lib.types.enum ["default" "performance" "balance_performance" "balance_power" "power"];
      default = "balance_performance";
    };
  };
  check = settings: _:
    lib.optional (settings.shortTermWatts < settings.longTermWatts)
    "settings.intelPowerLimits.shortTermWatts must not be below longTermWatts";
  nixos = [./nixos.nix];
}
