# managed-by: desktop-nix-config-gentle-stack
{
  config,
  pkgs,
  ...
}: let
  engram = pkgs.callPackage ./engram-package.nix {};
in {
  home.packages = [engram];

  # The executable is immutable in /nix/store; only its SQLite data is mutable.
  home.sessionVariables = {
    ENGRAM_BIN = "${engram}/bin/engram";
    ENGRAM_DATA_DIR = "${config.home.homeDirectory}/.engram";
    GENTLE_AI_HOME = "${config.home.homeDirectory}/.gentle-ai";
    GENTLE_AI_ENGRAM_BIN = "${engram}/bin/engram";
    GENTLE_AI_NO_SELF_UPDATE = "1";
  };
}
