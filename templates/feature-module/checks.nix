{
  pkgs,
  lib,
}: let
  feature = import ./default.nix {inherit lib;};
  validDataDirectory = import ./validation.nix {inherit lib;};

  evaluate = dataDirectory:
    lib.evalModules {
      modules = [
        {
          inherit (feature) options;
          config.dataDirectory = dataDirectory;
        }
      ];
    };

  valid = evaluate "/var/lib/example-feature";
  invalidType = builtins.tryEval (builtins.deepSeq (evaluate "relative/path").config.dataDirectory null);
in
  assert valid.config.dataDirectory == "/var/lib/example-feature";
  assert !invalidType.success;
  assert !(validDataDirectory "/var/lib/../etc");
  assert !(validDataDirectory "/var//lib/example-feature");
    pkgs.runCommand "example-feature-schema" {} ''
      touch "$out"
    ''
