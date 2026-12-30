{
  config,
  lib,
  pkgs,
  hostMetadata,
  ...
}: let
  cfg = hostMetadata.settings.persistAudit;
  persisted = import ../../../flake/persisted-paths.nix {inherit lib;} config;

  persistAudit = pkgs.writeShellApplication {
    name = "persist-audit";
    runtimeInputs = [pkgs.coreutils pkgs.findutils pkgs.jq];
    runtimeEnv = {
      PERSISTED_PATHS = "${pkgs.writeText "persisted-paths.json" (builtins.toJSON persisted)}";
      SCAN_PATHS = lib.concatStringsSep "\n" cfg.scanPaths;
    };
    text = builtins.readFile ./audit.sh;
  };
in
  lib.mkIf hostMetadata.features.persistAudit {
    environment.systemPackages = [persistAudit];
  }
