# Loads the package set of the active work profile (modules/profiles).
{workProfile, ...}: let
  manifest = ../profiles + "/${workProfile}";
in {
  imports =
    if builtins.pathExists (manifest + "/default.nix")
    then (import manifest).home
    else throw "Unknown work profile: ${workProfile}";
}
