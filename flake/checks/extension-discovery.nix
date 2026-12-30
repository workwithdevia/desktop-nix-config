# A declarations repository may add profiles but never redefine core ones.
{
  pkgs,
  lib,
}: let
  discoverWith = extraRoot: import ../discover.nix {inherit lib extraRoot;};
  core = (import ../discover.nix {inherit lib;}).workProfiles;
  extended = (discoverWith ./fixtures/extension).workProfiles;
  clash = builtins.tryEval (builtins.deepSeq (discoverWith ./fixtures/clash).workProfiles true);
in
  assert extended
  == lib.sort builtins.lessThan (core ++ ["ExampleExtension"])
  || throw "an external work profile was not discovered";
  assert !clash.success || throw "a core work profile was silently redefined";
    pkgs.runCommand "extension-discovery" {} ''
      touch "$out"
    ''
