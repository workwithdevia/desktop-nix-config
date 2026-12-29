# DSP tuning of the surround profiles (data only).
let
  # ============================================================
  # SURROUND PROFILES (4.0: FL FR RL RR)
  #
  #   RL = delay( filters( rearSame*L + rearOpp*R ) )
  #   RR = delay( filters( rearSame*R + rearOpp*L ) )
  #
  # makeupDb : overall gain (lower it if it sounds squashed)
  # rearDb   : extra gain for the rear speakers only
  # bassCutHz: cuts bass that the 3 W speakers cannot reproduce
  # ============================================================
  profiles = {
    music = {
      nodeName = "realtek_surround_music";
      description = "Surround Music 4.0";
      priority = 1200;

      makeupDb = 9.0;
      rearDb = 4.0;
      releaseS = 0.4;

      bassCutHz = 90.0;
      trebleHz = 9000.0;
      trebleDb = 1.5;

      dialogGain = 0.0;

      rearSame = 0.90;
      rearOpp = -0.25;
      rearHpHz = 160.0;
      rearLpHz = 8000.0;
      rearDelayS = 0.014;
    };

    cine = {
      nodeName = "realtek_surround_cine";
      description = "Surround Movie 4.0";
      priority = 1100;

      makeupDb = 10.0;
      rearDb = 4.0;
      releaseS = 0.3;

      bassCutHz = 90.0;
      trebleHz = 8000.0;
      trebleDb = 1.0;

      # Reinforces voices (phantom center).
      dialogGain = 0.6;

      rearSame = 1.00;
      rearOpp = -0.35;
      rearHpHz = 120.0;
      rearLpHz = 7000.0;
      rearDelayS = 0.022;
    };
  };
in
  profiles
